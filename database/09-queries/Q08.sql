-- Q08 • Dönemdeki geçerli tahsilatların ortalama, en küçük ve en büyük tutarı nedir?
-- @StartAt dahil, @EndAt hariçtir. Aralık, İstanbul yerel saatinde ödeme anına uygulanır.
-- Payment tablosu PaymentReversal ile soldan eşleşir. İptal kaydı olan makbuzlar dışarıda kalır.
-- Çıktı makbuz adedi ile TL cinsinden ortalama, en düşük ve en yüksek tutardır.
-- Geçerli ödeme yoksa adet sıfır, tutarlar NULL olur. Küçük örnekte 300 ve 400 TL geçerlidir.
-- Beklenen tek satırda adet 2, ortalama 350, en az 300 ve en çok 400 TL'dir.
DECLARE @StartAt datetime2(3)='20260901', @EndAt datetime2(3)='20261101';

SELECT COUNT(*) AS Adet, CONVERT(decimal(12,2),AVG(p.Amount)) AS Ortalama,
       MIN(p.Amount) AS EnAz, MAX(p.Amount) AS EnCok
FROM yys.Payment p
LEFT JOIN yys.PaymentReversal r ON r.PaymentId=p.Id
WHERE p.PaidAt>=@StartAt AND p.PaidAt<@EndAt AND r.Id IS NULL;
