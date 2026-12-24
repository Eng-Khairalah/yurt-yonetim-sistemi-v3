-- M05 • Yalnız bilinen geçmişi, İstanbul yerel saatinde yeniden kur.
-- Tam aynı milisaniyedeki son geçiş, en büyük kimlikle belirlenir.
CREATE OR ALTER FUNCTION yys.LeaveDecisionsAt(@At datetime2(3))
RETURNS TABLE
AS RETURN
(
    SELECT l.Id AS LeaveRequestId,l.StayId,l.StartAt,l.EndAt,d.[Status],d.ChangedAt
    FROM yys.LeaveRequest l
    CROSS APPLY (
        SELECT TOP(1) h.[Status],h.ChangedAt
        FROM yys.LeaveStatusHistory h
        WHERE h.LeaveRequestId=l.Id AND h.ChangedAt<=@At
        ORDER BY h.ChangedAt DESC,h.Id DESC
    ) d
);
GO
-- Eşik anı dahil değildir. Makbuz, iptal ve düzenleme anı aynı sınıra göre süzülür.
CREATE OR ALTER FUNCTION yys.ChargeBalancesBefore(@Limit datetime2(3))
RETURNS TABLE
AS RETURN
(
    WITH Net AS (
        SELECT p.ChargeId,CONVERT(decimal(12,2),SUM(p.Amount)) AS Paid
        FROM yys.Payment p
        LEFT JOIN yys.PaymentReversal r ON r.PaymentId=p.Id AND r.ReversedAt<@Limit
        WHERE p.PaidAt<@Limit AND r.Id IS NULL
        GROUP BY p.ChargeId
    )
    SELECT c.Id AS ChargeId,c.StayId,c.IssuedAt,c.DueDate,c.Amount,
           COALESCE(n.Paid,0) AS Paid,c.Amount-COALESCE(n.Paid,0) AS Balance
    FROM yys.Charge c
    LEFT JOIN Net n ON n.ChargeId=c.Id
    WHERE c.IssuedAt<@Limit
);
GO
