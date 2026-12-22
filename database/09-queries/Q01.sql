-- Q01 • Şu anda hangi öğrenci hangi yatakta kalıyor?
-- Parametre yok. Öğrenci numarası, ad soyad ve ayrı bina, oda ve yatak kodları döner.
-- Student → Stay → Placement zincirinde yalnızca açık kayıtlar alınır.
-- Bed, Room ve Block ile INNER JOIN, yatak kodunu bina ve oda içinde tanımlar.
-- Küçük örnekte 1042 A / 101 / 02'de, 1043 A / 101 / 01'de kalır. Eski yataklar görünmez.
SELECT s.[Number] AS [Öğrenci no],
       CONCAT(s.[FirstName], N' ', s.[LastName]) AS [Ad soyad],
       b.[Code] AS [Bina], r.[Number] AS [Oda], d.[Code] AS [Yatak]
FROM [yys].[Student] AS s
INNER JOIN [yys].[Stay] AS t ON t.[StudentId] = s.[Id]
INNER JOIN [yys].[Placement] AS p ON p.[StayId] = t.[Id]
INNER JOIN [yys].[Bed] AS d ON d.[Id] = p.[BedId]
INNER JOIN [yys].[Room] AS r ON r.[Id] = d.[RoomId]
INNER JOIN [yys].[Block] AS b ON b.[Id] = r.[BlockId]
WHERE t.[EndAt] IS NULL AND p.[EndAt] IS NULL
ORDER BY s.[Number], p.[Id];
