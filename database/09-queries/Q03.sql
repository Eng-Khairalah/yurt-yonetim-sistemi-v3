-- Q03 • Hangi odaların kullanılabilir yataklarının tümü dolu?
-- Parametre yok. Bina ve oda kodları, fiziksel kapasite, dolu yatak sayısı ve işletme kapasitesi döner.
-- vBeds, Bed ve Room durumunu açık Placement kaydıyla birleştirir.
-- WHERE kaldırılan yatakları ayırır. GROUP BY her odayı ayrı sayar.
-- HAVING, pozitif işletme kapasitesi kadar açık yerleştirmesi olan odaları seçer.
-- Küçük örnekte yalnızca A / 101 görünür. İki yatağın ikisi de doludur.
SELECT v.[BlockCode] AS [Bina], v.[RoomNumber] AS [Oda],
       COUNT(*) AS [Kapasite],
       COUNT(v.[PlacementId]) AS [Dolu],
       COUNT(CASE WHEN v.[Enabled] = 1 THEN 1 END) AS [İşletme kapasitesi]
FROM [yys].[vBeds] AS v
WHERE v.[State] <> N'Kaldırıldı'
GROUP BY v.[BlockCode], v.[RoomNumber], v.[RoomId]
HAVING COUNT(v.[PlacementId]) > 0
   AND COUNT(v.[PlacementId]) = COUNT(CASE WHEN v.[Enabled] = 1 THEN 1 END)
ORDER BY v.[BlockCode], v.[RoomNumber], v.[RoomId];
