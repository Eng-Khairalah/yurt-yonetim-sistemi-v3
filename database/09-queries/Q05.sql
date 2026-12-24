-- Q05 • Seçilen öğrenci hangi tarihlerde hangi yataklarda kaldı?
-- @Number öğrenci numarasıdır. Öğrenci no, bina, oda, yatak, başlangıç ve bitiş döner.
-- Student, Stay ve Placement geçmişin tamamını verir. Bed, Room ve Block
-- birleşimleri konum bileşenlerini ayrı döndürür. Sonu NULL olan dönem hâlâ açıktır.
-- Küçük örnekte 1043, 1 Eylül 2026 saat 10.00'da B / 204 / 01'e yerleşir.
-- 15 Eylül saat 10.00'da eski kayıt biter ve aynı anda A / 101 / 01 kaydı başlar.
DECLARE @Number nvarchar(20) = N'1043';
SELECT s.[Number] AS [Öğrenci no],
       b.[Code] AS [Bina], r.[Number] AS [Oda], d.[Code] AS [Yatak],
       p.[StartAt] AS [Başlangıç], p.[EndAt] AS [Bitiş]
FROM [yys].[Student] AS s
INNER JOIN [yys].[Stay] AS t ON t.[StudentId] = s.[Id]
INNER JOIN [yys].[Placement] AS p ON p.[StayId] = t.[Id]
INNER JOIN [yys].[Bed] AS d ON d.[Id] = p.[BedId]
INNER JOIN [yys].[Room] AS r ON r.[Id] = d.[RoomId]
INNER JOIN [yys].[Block] AS b ON b.[Id] = r.[BlockId]
WHERE s.[Number] = @Number
ORDER BY p.[StartAt], p.[Id];
