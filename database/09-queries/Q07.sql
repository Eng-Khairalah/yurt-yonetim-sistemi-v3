-- Q07 • Seçilen günün sonunda hangi tahakkukların vadesi geçmişti?
-- @AsOf İstanbul takviminde gün sonunu belirtir. Vade günü gecikme sayılmaz.
-- Charge, Stay ve Student birlikte borçluyu belirler. Gün sonuna kadar iptal edilmemiş
-- makbuzlar Payment ve PaymentReversal üzerinden önce tahakkuk başına toplanır.
-- LEFT JOIN ödemesiz tahakkukları da korur. Daha sonraki ödeme ve iptaller geçmişi değiştirmez.
-- Çıktı öğrenci numarası ve adı, son ödeme günü, gecikme gün sayısı ve kalan TL tutarıdır.
-- Küçük örnekte 1042, 1043 ve 1044 için 40'ar gün, sırasıyla 1.000, 700 ve 400 TL beklenir.
DECLARE @AsOf date='20261015';
DECLARE @Limit datetime2(3)=DATEADD(day,1,@AsOf);

WITH Net AS (
    SELECT p.ChargeId, CONVERT(decimal(12,2),SUM(p.Amount)) AS Paid
    FROM yys.Payment p
    LEFT JOIN yys.PaymentReversal r ON r.PaymentId=p.Id AND r.ReversedAt<@Limit
    WHERE p.PaidAt<@Limit AND r.Id IS NULL
    GROUP BY p.ChargeId
)
SELECT s.[Number] AS Numara, CONCAT(s.FirstName,N' ',s.LastName) AS AdSoyad,
       c.DueDate AS Vade, DATEDIFF(day,c.DueDate,@AsOf) AS GecikmeGunu,
       c.Amount-COALESCE(n.Paid,0) AS Kalan
FROM yys.Charge c
INNER JOIN yys.Stay h ON h.Id=c.StayId
INNER JOIN yys.Student s ON s.Id=h.StudentId
LEFT JOIN Net n ON n.ChargeId=c.Id
WHERE c.DueDate<@AsOf AND c.Amount>COALESCE(n.Paid,0)
ORDER BY GecikmeGunu DESC, s.[Number], c.Id;
