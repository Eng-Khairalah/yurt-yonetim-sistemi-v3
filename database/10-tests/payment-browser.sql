-- H03 • retry.spec.ts çalıştıktan sonra değişiklikleri ayrı SQL bağlantısıyla doğrula.
IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]_%' OR NOT EXISTS (
    SELECT 1 FROM sys.extended_properties WHERE [class]=0 AND [name]=N'YYS.Project'
      AND CONVERT(nvarchar(128),[value])=N'yurt-v3:67ac3c4d:'+DB_NAME()
) THROW 51989,N'Yalıtılmış test hedefi gerekli.',7;

DECLARE @expected TABLE (
    StudentNumber nvarchar(20) PRIMARY KEY, Period date, Amount decimal(12,2),
    Installments int, Paid decimal(12,2), Balance decimal(12,2)
);
INSERT @expected VALUES
    (N'1044','20260901',12.75,1,412.75,387.25),
    (N'2221','20261001',250.00,2,1000.00,0.00);

-- İki örnekte de ilk makbuz örnek yüklemesine aittir.
DECLARE @actual TABLE (
    StudentNumber nvarchar(20) PRIMARY KEY, ChargeId int, Paid decimal(12,2),
    Balance decimal(12,2), Payments int, Recorded int, Acknowledged int, Traces int
);
INSERT @actual
SELECT s.[Number],b.ChargeId,b.Paid,b.Balance,
       (SELECT COUNT(*) FROM yys.Payment p WHERE p.ChargeId=b.ChargeId),
       (SELECT COUNT(*) FROM yys.PaymentIntent i WHERE i.ChargeId=b.ChargeId),
       (SELECT COUNT(*)
        FROM yys.PaymentIntent i JOIN yys.Payment p ON p.RequestKey=i.RequestKey
        JOIN yys.Account a ON a.Id=i.AccountId
        WHERE i.ChargeId=b.ChargeId AND p.ChargeId=i.ChargeId AND i.Amount=e.Amount
          AND p.Amount=i.Amount AND i.[Mode]=N'Personel' AND a.Username=N'admin'
          AND i.AcknowledgedAt IS NOT NULL AND i.CancelledAt IS NULL
          AND NOT EXISTS(SELECT 1 FROM yys.PaymentReversal r WHERE r.PaymentId=p.Id)),
       (SELECT COUNT(*) FROM yys.Payment p
        JOIN yys.PaymentIntent i ON i.RequestKey=p.RequestKey
        JOIN yys.AuditEvent ae ON ae.RecordId=p.Id AND ae.Entity=N'Payment'
          AND ae.[Action]=N'INSERT' AND ae.AccountId=i.AccountId
        WHERE p.ChargeId=b.ChargeId)
FROM @expected e JOIN yys.Student s ON s.[Number]=e.StudentNumber
JOIN yys.vBalances b ON b.StudentId=s.Id AND b.[Period]=e.[Period]
JOIN yys.FeeType f ON f.Id=b.FeeTypeId AND f.Name=N'Yurt';

IF EXISTS (
    SELECT 1 FROM @expected e LEFT JOIN @actual a ON a.StudentNumber=e.StudentNumber
    WHERE a.ChargeId IS NULL OR a.Paid<>e.Paid OR a.Balance<>e.Balance
       OR a.Payments<>e.Installments+1 OR a.Recorded<>e.Installments
       OR a.Acknowledged<>e.Installments OR a.Traces<>e.Installments
) THROW 51989,N'H03 tahsilat, teslim edilen makbuz, işlem izi veya bakiye uyuşmuyor.',8;

IF EXISTS (
    SELECT p.Id FROM @actual a
    JOIN yys.Payment p ON p.ChargeId=a.ChargeId
    JOIN yys.PaymentIntent i ON i.RequestKey=p.RequestKey
    LEFT JOIN yys.AuditEvent ae ON ae.RecordId=p.Id AND ae.Entity=N'Payment' AND ae.[Action]=N'INSERT'
    GROUP BY p.Id HAVING COUNT(ae.Id)<>1
) THROW 51989,N'H03 her makbuzun tam bir oluşturma izi olmalı.',9;

SELECT N'H03' AS Test,StudentNumber AS Numara,Recorded AS YeniMakbuz,
       Acknowledged AS Teslim,Traces AS IslemIzi,Paid AS Tahsilat,Balance AS Bakiye
FROM @actual ORDER BY StudentNumber;
