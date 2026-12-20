-- Q11 • Hiç görev almayanlar dahil her çalışana kaç görev atanmıştır?
-- Parametre yoktur. Staff tablosundan StaffDuty tablosuna LEFT JOIN tüm personeli korur.
-- Yalnız atama kimlikleri sayılır. Aynı görevin farklı vardiyaları ayrı atamalardır.
-- Çıktı personel kodu, adı ve tüm tarihlerdeki atama sayısıdır.
-- Küçük örnekte P01 için 1, P02 için 2 ve P03 için 0 atama beklenir.
SELECT s.Code AS PersonelKodu, s.[Name] AS Personel, COUNT(a.Id) AS GorevSayisi
FROM yys.Staff s
LEFT JOIN yys.StaffDuty a ON a.StaffId=s.Id
GROUP BY s.Id,s.Code,s.[Name]
ORDER BY s.Code,s.Id;
