-- Q03 • Hangi odaların kullanılabilir yataklarının tümü dolu?
-- Parametre yok. Bina ve oda kodları, kullanılabilir kapasite ve dolu yatak sayısı döner.
-- vBeds, Bed ve Room durumunu açık Placement kaydıyla birleştirir.
-- WHERE bakım yataklarını ayırır. GROUP BY her odayı ayrı sayar.
-- HAVING, pozitif kapasitesi kadar açık yerleştirmesi olan odaları seçer.
-- Küçük örnekte yalnızca A / 101 görünür. İki yatağın ikisi de doludur.
SELECT v.[BlockCode] AS [Bina], v.[RoomNumber] AS [Oda],
       COUNT(*) AS [Kapasite],
       COUNT(v.[PlacementId]) AS [Dolu]
FROM [yys].[vBeds] AS v
WHERE v.[Enabled] = 1
GROUP BY v.[BlockCode], v.[RoomNumber], v.[RoomId]
HAVING COUNT(*) > 0 AND COUNT(v.[PlacementId]) = COUNT(*)
ORDER BY v.[BlockCode], v.[RoomNumber], v.[RoomId];
