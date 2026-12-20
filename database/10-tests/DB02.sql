-- DB02 • Kapalı dönemlerin sınırları, açık konaklamalar ve dolu yatak koruması.
IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]_%' OR NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE [class] = 0 AND [name] = N'YYS.Project'
      AND CONVERT(nvarchar(128), [value]) = N'yurt-v3:67ac3c4d:' + DB_NAME()
)
    THROW 51900, N'Yalnızca bu projeye ait test veritabanı kullanılabilir.', 1;
IF @@TRANCOUNT <> 0 OR (@@OPTIONS & 2) <> 0
    THROW 51900, N'Yeni bağlantıda, açık işlem olmadan çalıştırın.', 2;
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @tag nvarchar(12) = N'DB02' + LEFT(CONVERT(nvarchar(36), NEWID()), 8);
INSERT [yys].[Block] ([Code], [Name]) VALUES (@tag, N'DB02 test binası');
DECLARE @block int = SCOPE_IDENTITY();
INSERT [yys].[Room] ([BlockId], [Number]) VALUES (@block, N'101');
DECLARE @room int = SCOPE_IDENTITY();
INSERT [yys].[Bed] ([RoomId], [Code]) VALUES (@room, N'01');
DECLARE @bed1 int = SCOPE_IDENTITY();
INSERT [yys].[Student] ([Number], [FirstName], [LastName], [BirthDate])
VALUES (@tag, N'Ekin', N'Deneme', '20030109');
DECLARE @student int = SCOPE_IDENTITY();
INSERT [yys].[Student] ([Number], [FirstName], [LastName], [BirthDate])
VALUES (@tag + N'B', N'Deniz', N'Deneme', '20040902');
DECLARE @other int = SCOPE_IDENTITY();
INSERT [yys].[Bed] ([RoomId], [Code]) VALUES (@room, N'02');
DECLARE @bed2 int = SCOPE_IDENTITY();

-- Geçmişi yüklerken konaklamaları önce aç, yerleştirmeleri ekle, ardından kapat.
INSERT [yys].[Stay] ([StudentId], [StartAt]) VALUES (@student, '20250301');
DECLARE @past1 int = SCOPE_IDENTITY();
INSERT [yys].[Stay] ([StudentId], [StartAt]) VALUES (@other, '20250301');
DECLARE @past2 int = SCOPE_IDENTITY();

-- 2 Mart sınırında hem konaklamanın yatağı hem ilk yatağın sakini değişiyor.
INSERT [yys].[Placement] ([StayId], [BedId], [StartAt], [EndAt]) VALUES
    (@past1, @bed1, '20250301', '20250302'),
    (@past1, @bed2, '20250302', '20250303'),
    (@past2, @bed1, '20250302', '20250303');
IF (SELECT COUNT(*) FROM [yys].[Placement] WHERE [StayId] IN (@past1, @past2)) <> 3
    THROW 51920, N'Bitişik yerleştirmeler kabul edilmedi.', 1;

-- İlk gün ikinci yatak boştur ancak ilk öğrenci başka yataktadır.
BEGIN TRY
    INSERT [yys].[Placement] ([StayId], [BedId], [StartAt], [EndAt])
    VALUES (@past1, @bed2, '2025-03-01T10:00:00', '2025-03-01T11:00:00');
    THROW 51920, N'Geçmişte aynı öğrenciye iki yatak verildi.', 2;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51007 THROW;
    PRINT CONCAT(N'DB02 • Konaklama için çakışan yerleştirme reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
-- İkinci öğrenci bu saatte başka yatakta değildir, yalnızca yatak çakışır.
BEGIN TRY
    INSERT [yys].[Placement] ([StayId], [BedId], [StartAt], [EndAt])
    VALUES (@past2, @bed1, '2025-03-01T10:00:00', '2025-03-01T11:00:00');
    THROW 51920, N'Geçmişte aynı yatağa iki öğrenci yerleştirildi.', 3;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51007 THROW;
    PRINT CONCAT(N'DB02 • Yatak için çakışan yerleştirme reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
UPDATE [yys].[Stay] SET [EndAt] = '20250303' WHERE [Id] IN (@past1, @past2);
INSERT [yys].[Stay] ([StudentId], [StartAt], [EndAt]) VALUES (@student, '20250303', '20250304');
BEGIN TRY
    INSERT [yys].[Stay] ([StudentId], [StartAt], [EndAt]) VALUES (@student, '20250302', '20250304');
    THROW 51920, N'Öğrencinin çakışan konaklaması kabul edildi.', 4;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51007 THROW;
    PRINT CONCAT(N'DB02 • Bitişik konaklama kabul edildi, çakışan reddedildi. Hata ', ERROR_NUMBER());
END CATCH;

-- Yordamlar üzerinden iki farklı çakışma. Kazanan öğrencinin kaydı değişmemeli.
EXEC [yys].[usp_CheckIn] @student, @bed1;
BEGIN TRY
    EXEC [yys].[usp_CheckIn] @other, @bed1;
    THROW 51920, N'Dolu yatağa ikinci öğrenci kabul edildi.', 5;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51005 THROW;
    PRINT CONCAT(N'DB02 • Dolu yatak reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
BEGIN TRY
    EXEC [yys].[usp_CheckIn] @student, @bed2;
    THROW 51920, N'İkinci açık konaklama kabul edildi.', 6;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51002 THROW;
    PRINT CONCAT(N'DB02 • İkinci açık konaklama reddedildi. Hata ', ERROR_NUMBER());
END CATCH;

-- Dolu ve boş yatağı birlikte kapatma isteği bütünüyle reddedilmeli.
BEGIN TRY
    UPDATE [yys].[Bed] SET [Enabled] = 0 WHERE [RoomId] = @room;
    THROW 51920, N'Dolu yatak kapatıldı.', 7;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51002, 51005) THROW;
    PRINT CONCAT(N'DB02 • Yatak kapatma reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
BEGIN TRY
    UPDATE [yys].[Room] SET [Enabled] = 0 WHERE [Id] = @room;
    THROW 51920, N'Öğrenci kalan oda kapatıldı.', 8;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51002, 51005) THROW;
    PRINT CONCAT(N'DB02 • Oda kapatma reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
IF NOT EXISTS (SELECT 1 FROM [yys].[vBeds] WHERE [BedId] = @bed1 AND [StudentId] = @student AND [Enabled] = 1)
    OR NOT EXISTS (SELECT 1 FROM [yys].[vBeds] WHERE [BedId] = @bed2 AND [State] = N'Boş')
    OR (SELECT COUNT(*) FROM [yys].[Placement] WHERE [BedId] IN (@bed1, @bed2)) <> 4
    OR (SELECT COUNT(*) FROM [yys].[Stay] WHERE [StudentId] IN (@student, @other)) <> 4
    OR @@TRANCOUNT <> 0
    THROW 51920, N'Reddedilen işlemden sonra konaklama veya kapasite değişti.', 9;
EXEC [yys].[usp_CheckIn] @other, @bed2;
IF NOT EXISTS (SELECT 1 FROM [yys].[vBeds] WHERE [BedId] = @bed2 AND [StudentId] = @other)
    THROW 51920, N'İkinci öğrenci boş yatağa yerleşemedi.', 10;
SELECT N'DB02' AS [Test], [Label], [State], [StudentId], [StayId], [PlacementId]
FROM [yys].[vBeds] WHERE [RoomId] = @room ORDER BY [BedCode];
