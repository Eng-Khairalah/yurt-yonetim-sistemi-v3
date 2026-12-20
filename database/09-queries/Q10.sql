-- Q10 • Açık konaklaması olan her öğrencinin son kapı hareketi nedir?
-- Parametre yoktur. Stay ile Student eşleşir. GateEvent her konaklama için en yeni olay
-- önce gelecek biçimde sıralanır. Aynı saat için kimlik, sıralamayı kesinleştirir.
-- LEFT JOIN koşulundaki sıra filtresi, hiç hareketi olmayan kişileri sonuçta tutar.
-- Çıktı öğrenci numarası, adı, son yön ve olay anıdır. Olay yoksa son iki alan NULL kalır.
-- Küçük örnekte 1042 için 14 Ekim'de Çıkış görülür. 1043 için iki alan da boştur.
WITH Hareket AS (
    SELECT g.StayId, g.Direction, g.EventAt,
           ROW_NUMBER() OVER (PARTITION BY g.StayId ORDER BY g.EventAt DESC, g.Id DESC) AS Sira
    FROM yys.GateEvent g
)
SELECT s.[Number] AS Numara, CONCAT(s.FirstName,N' ',s.LastName) AS AdSoyad,
       m.Direction AS SonHareket, m.EventAt AS HareketAni
FROM yys.Stay h
INNER JOIN yys.Student s ON s.Id=h.StudentId
LEFT JOIN Hareket m ON m.StayId=h.Id AND m.Sira=1
WHERE h.EndAt IS NULL
ORDER BY s.[Number], h.Id;
