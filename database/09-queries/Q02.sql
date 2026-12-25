-- Q02 • Her odada kaç fiziksel, dolu, boş ve bakımdaki yatak var?
-- Parametre yok. Bina ve oda kodları, fiziksel kapasite, durum sayıları ve işletme kapasitesi döner.
-- Block ve Room her odayı tanımlar. vBeds görünümüne LEFT JOIN yapıldığı için
-- yatağı olmayan odalar da listelenir. COUNT yalnızca CASE'in ürettiği
-- dolu değerleri sayar. Yalnızca kalıcı olarak kaldırılan yataklar fiziksel kapasite dışında kalır.
-- Küçük örnekte B / 204 için 2 fiziksel yatak, 1 boş, 1 bakımda ve 1 kullanılabilir yatak beklenir.
SELECT b.[Code] AS [Bina], r.[Number] AS [Oda],
       COUNT(CASE WHEN v.[State] <> N'Kaldırıldı' THEN 1 END) AS [Kapasite],
       COUNT(CASE WHEN v.[State] = N'Dolu' THEN 1 END) AS [Dolu],
       COUNT(CASE WHEN v.[State] = N'Boş' THEN 1 END) AS [Boş],
       COUNT(CASE WHEN v.[State] = N'Bakımda' THEN 1 END) AS [Bakımda],
       COUNT(CASE WHEN v.[Enabled] = 1 THEN 1 END) AS [İşletme kapasitesi]
FROM [yys].[Room] AS r
INNER JOIN [yys].[Block] AS b ON b.[Id] = r.[BlockId]
LEFT JOIN [yys].[vBeds] AS v ON v.[RoomId] = r.[Id]
GROUP BY b.[Code], r.[Number], r.[Id]
ORDER BY b.[Code], r.[Number], r.[Id];
