-- TX01 • SSMS'de ayrı, boş bir test veritabanında dosyanın tamamını çalıştırın.
-- İlk aktarım kalıcıdır. İkincisinde gerçek yordamın ilk yazması doğrulandıktan
-- sonra yalnızca bu testin öğrenci ve hedefi için geçici tetikleyici hata üretir.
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

DECLARE @tag nvarchar(12) = N'TX01' + LEFT(CONVERT(nvarchar(36), NEWID()), 8);
INSERT [yys].[Block] ([Code], [Name]) VALUES (@tag, N'TX01 test binası');
DECLARE @block int = SCOPE_IDENTITY();
INSERT [yys].[Room] ([BlockId], [Number]) VALUES (@block, N'101');
DECLARE @room int = SCOPE_IDENTITY();
INSERT [yys].[Bed] ([RoomId], [Code]) VALUES (@room, N'01');
DECLARE @bed1 int = SCOPE_IDENTITY();
INSERT [yys].[Student] ([Number], [FirstName], [LastName], [BirthDate])
VALUES (@tag, N'Ekin', N'Deneme', '20030109');
DECLARE @student int = SCOPE_IDENTITY();
INSERT [yys].[Bed] ([RoomId], [Code]) VALUES (@room, N'02');
DECLARE @bed2 int = SCOPE_IDENTITY();
INSERT [yys].[Bed] ([RoomId], [Code]) VALUES (@room, N'03');
DECLARE @bed3 int = SCOPE_IDENTITY();

EXEC [yys].[usp_CheckIn] @student, @bed1;
DECLARE @stay int, @first int, @current int;
SELECT @stay = [StayId], @first = [Id] FROM [yys].[Placement]
WHERE [BedId] = @bed1 AND [EndAt] IS NULL;
IF @first IS NULL THROW 51940, N'Başlangıç yerleştirmesi yok.', 1;

-- 1. Başarılı devir • 01 → 02. İki yerleştirme aynı sınır anını paylaşır.
SELECT N'COMMIT öncesi' AS [Aşama], [Id], [StayId], [BedId], [StartAt], [EndAt]
FROM [yys].[Placement] WHERE [StayId] = @stay;
WAITFOR DELAY '00:00:00.050';
EXEC [yys].[usp_TransferBed] @first, @bed2;
SELECT @current = p.[Id] FROM [yys].[Placement] AS p
JOIN [yys].[Placement] AS old ON old.[Id] = @first AND old.[EndAt] = p.[StartAt]
WHERE p.[StayId] = @stay AND p.[BedId] = @bed2 AND p.[EndAt] IS NULL;
-- XACT_STATE tablo okuyan bir ifadenin otomatik işlemini görmemelidir.
IF @@TRANCOUNT <> 0 OR XACT_STATE() <> 0
    THROW 51940, N'İlk devir açık işlem bıraktı.', 7;
IF @current IS NULL
   OR EXISTS (SELECT 1 FROM [yys].[Placement] WHERE [BedId] = @bed1 AND [EndAt] IS NULL)
    THROW 51940, N'İlk devir tamamlanmadı.', 2;

-- 2. Önceki satırlar, hedef ve tüm denetim izi için karşılaştırma tabanı.
DECLARE @audit bigint = (SELECT COUNT_BIG(*) FROM [yys].[AuditEvent]);
DECLARE @snapshot TABLE ([Id] int PRIMARY KEY, [StayId] int, [BedId] int, [StartAt] datetime2(3), [EndAt] datetime2(3));
INSERT @snapshot
SELECT [Id], [StayId], [BedId], [StartAt], [EndAt] FROM [yys].[Placement] WHERE [StayId] = @stay;
SELECT N'COMMIT sonrası / ROLLBACK öncesi' AS [Aşama], * FROM @snapshot ORDER BY [Id];
SELECT N'ROLLBACK öncesi' AS [Aşama], [Label], [State], [PlacementId], @audit AS [İz sayısı]
FROM [yys].[vBeds] WHERE [RoomId] = @room ORDER BY [BedCode];
IF NOT EXISTS (SELECT 1 FROM [yys].[vBeds] WHERE [BedId] = @bed3 AND [State] = N'Boş')
    THROW 51940, N'İkinci hedef başta boş olmalı.', 3;

-- 3. 02 → 03 denemesinde kapanan satırı işlem içinden görmeden 51941 üretilmez.
-- Nesne adı yalnızca bu oturumda üretilen GUID'den, koşullar sayısal anahtarlardan gelir.
DECLARE @object nvarchar(256) = N'[yys].' + QUOTENAME(N'TX01_' + CONVERT(nvarchar(36), NEWID()));
DECLARE @ddl nvarchar(max) = CONCAT(N'CREATE TRIGGER ', @object, N' ON [yys].[Placement]
AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1 FROM inserted AS i
        JOIN [yys].[Placement] AS old ON old.[Id] = ', @current, N'
            AND old.[StayId] = i.[StayId] AND old.[EndAt] = i.[StartAt]
        WHERE i.[StayId] = ', @stay, N' AND i.[BedId] = ', @bed3, N'
    ) THROW 51941, N''TX01 • Önceki yatak kapandı, yeni kayıt tamamlanmadan hata üretildi.'', 1;
END;');
DECLARE @drop nvarchar(max) = N'DROP TRIGGER ' + @object;
DECLARE @created bit = 0, @failure int;
BEGIN TRY
    EXEC sys.sp_executesql @ddl;
    SET @created = 1;
    WAITFOR DELAY '00:00:00.050';
    BEGIN TRY
        EXEC [yys].[usp_TransferBed] @current, @bed3;
        THROW 51940, N'Kontrollü hata oluşmadı.', 4;
    END TRY
    BEGIN CATCH
        SET @failure = ERROR_NUMBER();
        IF @failure <> 51941 THROW;
        PRINT ERROR_MESSAGE();
    END CATCH;
    IF @@TRANCOUNT <> 0 OR XACT_STATE() <> 0
        THROW 51940, N'Yordam açık işlem bıraktı.', 5;
    EXEC sys.sp_executesql @drop;
    SET @created = 0;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF @created = 1 AND OBJECT_ID(@object, N'TR') IS NOT NULL EXEC sys.sp_executesql @drop;
    THROW;
END CATCH;

-- 4. İki yönlü fark hem eksik hem fazladan satırları yakalar.
IF OBJECT_ID(@object, N'TR') IS NOT NULL
   OR EXISTS (SELECT * FROM @snapshot EXCEPT
              SELECT [Id], [StayId], [BedId], [StartAt], [EndAt] FROM [yys].[Placement] WHERE [StayId] = @stay)
   OR EXISTS (SELECT [Id], [StayId], [BedId], [StartAt], [EndAt] FROM [yys].[Placement] WHERE [StayId] = @stay
              EXCEPT SELECT * FROM @snapshot)
   OR NOT EXISTS (SELECT 1 FROM [yys].[vBeds] WHERE [BedId] = @bed2 AND [PlacementId] = @current AND [State] = N'Dolu')
   OR NOT EXISTS (SELECT 1 FROM [yys].[vBeds] WHERE [BedId] = @bed3 AND [State] = N'Boş' AND [PlacementId] IS NULL)
   OR (SELECT COUNT_BIG(*) FROM [yys].[AuditEvent]) <> @audit
    THROW 51940, N'Geri alma denetimi başarısız.', 6;
SELECT N'ROLLBACK sonrası' AS [Aşama], [Id], [StayId], [BedId], [StartAt], [EndAt]
FROM [yys].[Placement] WHERE [StayId] = @stay ORDER BY [Id];
SELECT N'ROLLBACK sonrası' AS [Aşama], [Label], [State], [PlacementId],
       (SELECT COUNT_BIG(*) FROM [yys].[AuditEvent]) AS [İz sayısı]
FROM [yys].[vBeds] WHERE [RoomId] = @room ORDER BY [BedCode];
DECLARE @state int = XACT_STATE(), @open int = @@TRANCOUNT;
SELECT N'TX01' AS [Test], @failure AS [Kontrollü hata], @open AS [Açık işlem],
       @state AS [İşlem durumu], OBJECT_ID(@object, N'TR') AS [Geçici tetikleyici];
