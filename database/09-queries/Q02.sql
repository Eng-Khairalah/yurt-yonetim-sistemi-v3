-- Q02 • Her odada kaç kullanıma açık, dolu ve boş yatak var?
-- Parametre yok. Bina ve oda kodları, kullanılabilir kapasite, dolu ve boş yatak sayısı döner.
-- Block ve Room her odayı tanımlar. vBeds görünümüne LEFT JOIN yapıldığı için
-- yatağı olmayan odalar da listelenir. COUNT yalnızca CASE'in ürettiği
-- dolu değerleri sayar. Bakımdaki yataklar hiçbir toplama katılmaz.
-- Küçük örnekte A / 101 için 2/2/0, B / 204 ve B / 205 için ayrı ayrı 1/0/1 beklenir.
SELECT b.[Code] AS [Bina], r.[Number] AS [Oda],
       COUNT(CASE WHEN v.[Enabled] = 1 THEN 1 END) AS [Kapasite],
       COUNT(CASE WHEN v.[State] = N'Dolu' THEN 1 END) AS [Dolu],
       COUNT(CASE WHEN v.[State] = N'Boş' THEN 1 END) AS [Boş]
FROM [yys].[Room] AS r
INNER JOIN [yys].[Block] AS b ON b.[Id] = r.[BlockId]
LEFT JOIN [yys].[vBeds] AS v ON v.[RoomId] = r.[Id]
GROUP BY b.[Code], r.[Number], r.[Id]
ORDER BY b.[Code], r.[Number], r.[Id];
