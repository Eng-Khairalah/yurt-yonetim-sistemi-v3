-- DB01 • Örnek veri yüklemeden, ayrı bir bağlantıda çalıştırın.
-- Her deneme kendi değişikliklerini geri alır. IDENTITY değerlerinde boşluk oluşabilir.
IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]_%' OR NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE [class] = 0 AND [name] = N'YYS.Project'
      AND CONVERT(nvarchar(128), [value]) = N'yurt-v3:67ac3c4d:' + DB_NAME()
)
    THROW 51901, N'DB01 yalnızca projenin test veritabanında çalışır.', 1;
IF @@TRANCOUNT <> 0 OR (@@OPTIONS & 2) <> 0
    THROW 51901, N'DB01 açık işlem veya örtük işlem kabul etmez.', 2;
SET NOCOUNT ON;
SET XACT_ABORT ON;

-- Aynı bina kodunu ikinci satırda kullanmak tekillik kuralını ihlal eder.
DECLARE @firstInserted bit = 0;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT [yys].[Block] ([Code], [Name]) VALUES (N'DB01', N'Deneme binası');
    SET @firstInserted = 1;
    INSERT [yys].[Block] ([Code], [Name]) VALUES (N'DB01', N'Diğer bina');
    THROW 51901, N'Yinelenen bina kodu kabul edildi.', 3;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF @firstInserted = 0 OR ERROR_NUMBER() NOT IN (2627, 2601) THROW;
    PRINT CONCAT(N'DB01 UNIQUE • Yinelenen bina kodu reddedildi. Hata ', ERROR_NUMBER());
END CATCH;

-- 547 hem FK hem CHECK için dönebilir. Hata metnindeki kısıt adını katalogla eşleştir.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT [yys].[Room] ([BlockId], [Number], [Enabled]) VALUES (2147483647, N'101', 1);
    THROW 51901, N'Olmayan binaya oda eklendi.', 4;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 547 OR NOT EXISTS (
        SELECT 1 FROM sys.foreign_keys
        WHERE [parent_object_id] = OBJECT_ID(N'yys.Room')
          AND [referenced_object_id] = OBJECT_ID(N'yys.Block')
          AND CHARINDEX([name], ERROR_MESSAGE()) > 0
    ) THROW;
    PRINT CONCAT(N'DB01 FK • Binasız oda reddedildi. Hata ', ERROR_NUMBER());
END CATCH;

BEGIN TRY
    BEGIN TRANSACTION;
    INSERT [yys].[Block] ([Code], [Name]) VALUES (N'DB01', NULL);
    THROW 51901, N'Bina adı NULL bırakılabildi.', 5;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 515 THROW;
    PRINT CONCAT(N'DB01 NOT NULL • Adsız bina reddedildi. Hata ', ERROR_NUMBER());
END CATCH;

-- Öğrenciyi aynı işlemde oluşturmak, eksik öğrenci hatasıyla karışmayı önler.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT [yys].[Student] ([Number], [FirstName], [LastName], [BirthDate])
    VALUES (N'987654', N'Ekin', N'Örnek', '20040101');
    DECLARE @student int = SCOPE_IDENTITY();
    INSERT [yys].[Stay] ([StudentId], [StartAt], [EndAt])
    VALUES (@student, '2025-10-03T10:00:00', '2025-10-02T10:00:00');
    THROW 51901, N'Başlangıçtan önce biten konaklama kabul edildi.', 6;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF ERROR_NUMBER() <> 547 OR NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE [parent_object_id] = OBJECT_ID(N'yys.Stay')
          AND CHARINDEX([name], ERROR_MESSAGE()) > 0
    ) THROW;
    PRINT CONCAT(N'DB01 CHECK • Ters tarih aralığı reddedildi. Hata ', ERROR_NUMBER());
END CATCH;

-- DEFAULT değerini katalog ifadesinden değil, yeni yataktan oku.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT [yys].[Block] ([Code], [Name]) VALUES (N'DB01', N'Deneme binası');
    DECLARE @block int = SCOPE_IDENTITY();
    INSERT [yys].[Room] ([BlockId], [Number], [Enabled]) VALUES (@block, N'101', 1);
    DECLARE @room int = SCOPE_IDENTITY();
    INSERT [yys].[Bed] ([RoomId], [Code]) VALUES (@room, N'01');
    DECLARE @bed int = SCOPE_IDENTITY(), @actual bit;
    SELECT @actual = [Enabled] FROM [yys].[Bed] WHERE [Id] = @bed;
    IF @actual IS NULL OR @actual <> 1
        THROW 51901, N'Yatak varsayılan olarak etkin değil.', 7;
    ROLLBACK TRANSACTION;
    PRINT CONCAT(N'DB01 DEFAULT • Bed.Enabled = ', @actual);
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
IF @@TRANCOUNT <> 0 OR XACT_STATE() <> 0
    THROW 51901, N'DB01 sonunda açık işlem kaldı.', 8;
PRINT N'DB01 • Beş deneme tamamlandı. Açık işlem yok.';
