-- Q04 • Hangi kayıtlı öğrencilerin açık konaklaması yok?
-- Parametre yok. Öğrenci numarası ile ad soyad döner.
-- Student satırı için ilişkili Stay alt sorgusunda açık kayıt aranır.
-- NOT EXISTS geçmiş konaklamaları çoğaltmadan hem ayrılanları hem de
-- hiç yerleşmeyenleri bulur. Küçük örnekte 1044 ayrılmış, 1045 hiç yerleşmemiştir.
SELECT s.[Number] AS [Öğrenci no],
       CONCAT(s.[FirstName], N' ', s.[LastName]) AS [Ad soyad]
FROM [yys].[Student] AS s
WHERE NOT EXISTS (
    SELECT 1 FROM [yys].[Stay] AS t
    WHERE t.[StudentId] = s.[Id] AND t.[EndAt] IS NULL
)
ORDER BY s.[Number], s.[Id];
