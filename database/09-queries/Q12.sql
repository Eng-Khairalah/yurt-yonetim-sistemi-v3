-- Q12 • Seçilen dönemde ayrılan hangi öğrencilerin o konaklamadan hâlâ borcu var?
-- @StartAt dahil, @EndAt hariçtir. Aralık İstanbul yerel saatinde ayrılma anına uygulanır.
-- Stay ve Student iç birleşimi ayrılanı, vBalances ise tahakkuk başına güncel net borcu verir.
-- Konaklama kimliğiyle gruplama yeniden girişte oluşan borçları eski dönemden ayrı tutar.
-- HAVING ile yalnız pozitif bakiyeler seçilir. Çıktı öğrenci numarası, adı, ayrılma anı ve kalan TL'dir.
-- Küçük örnekte yalnız 1044 numaralı Öykü Yılmaz 30 Eylül'de ayrılmış ve 400 TL borçludur.
DECLARE @StartAt datetime2(3)='20260901', @EndAt datetime2(3)='20261101';

SELECT s.[Number] AS Numara, CONCAT(s.FirstName,N' ',s.LastName) AS AdSoyad,
       h.EndAt AS AyrilmaAni, SUM(b.Balance) AS Kalan
FROM yys.Stay h
INNER JOIN yys.Student s ON s.Id=h.StudentId
INNER JOIN yys.vBalances b ON b.StayId=h.Id
WHERE h.EndAt>=@StartAt AND h.EndAt<@EndAt
GROUP BY h.Id,h.EndAt,s.[Number],s.FirstName,s.LastName
HAVING SUM(b.Balance)>0
ORDER BY h.EndAt,s.[Number],h.Id;
