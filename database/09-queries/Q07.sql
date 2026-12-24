-- Q07 • Seçilen günün sonunda hangi tahakkukların vadesi geçmişti?
-- @AsOf İstanbul takvimindedir. Vade günü gecikme sayılmaz.
-- ChargeBalancesBefore, ertesi gün 00.00'dan önce düzenlenen tahakkukları seçer.
-- Düzenleme anı belirsiz eski tahakkuk hariçtir. Dönem tarihi düzenleme tarihi değildir.
-- İşlev Payment tutarlarını tahakkuk başına toplar, sınırdan önce iptal edilmiş
-- makbuzları PaymentReversal ile dışlar. LEFT JOIN ödemesiz tahakkukları da korur.
-- Stay ve Student borçluyu belirler. Çıktı numara, ad, vade, gecikme günü ve kalan TL'dir.
-- Yeni küçük örnekte 1042, 1043 ve 1044 için 40'ar gün, sırasıyla 1.000, 700 ve 400 TL beklenir.
DECLARE @AsOf date='20261015';
DECLARE @Limit datetime2(3)=DATEADD(day,1,@AsOf);

SELECT s.[Number] AS Numara, CONCAT(s.FirstName,N' ',s.LastName) AS AdSoyad,
       c.DueDate AS Vade, DATEDIFF(day,c.DueDate,@AsOf) AS GecikmeGunu, c.Balance AS Kalan
FROM yys.ChargeBalancesBefore(@Limit) c
INNER JOIN yys.Stay h ON h.Id=c.StayId
INNER JOIN yys.Student s ON s.Id=h.StudentId
WHERE c.DueDate<@AsOf AND c.Balance>0
ORDER BY GecikmeGunu DESC, s.[Number], c.ChargeId;
