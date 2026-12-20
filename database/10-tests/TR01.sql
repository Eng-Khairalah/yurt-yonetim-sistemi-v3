-- TR01 • Test bağlantısında yordamı atlayıp doğrudan izin tablosuna yaz.
-- Amaç tek ifadede birden fazla satırın doğru ve atomik işlenmesini sınamaktır.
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

DECLARE @tag nvarchar(12) = N'TR01' + LEFT(CONVERT(nvarchar(36), NEWID()), 8);
INSERT [yys].[Block] ([Code], [Name]) VALUES (@tag, N'TR01 test binası');
DECLARE @block int = SCOPE_IDENTITY();
INSERT [yys].[Room] ([BlockId], [Number]) VALUES (@block, N'101');
DECLARE @room int = SCOPE_IDENTITY();
INSERT [yys].[Bed] ([RoomId], [Code]) VALUES (@room, N'01');
DECLARE @bed1 int = SCOPE_IDENTITY();
INSERT [yys].[Student] ([Number], [FirstName], [LastName], [BirthDate])
VALUES (@tag, N'Ekin', N'Deneme', '20030109');
DECLARE @student int = SCOPE_IDENTITY();
EXEC [yys].[usp_CheckIn] @student, @bed1;
DECLARE @stay int = (SELECT [Id] FROM [yys].[Stay] WHERE [StudentId] = @student AND [EndAt] IS NULL);
DECLARE @day datetime2(3) = DATEADD(day, 1, [yys].[LocalNow]());
DECLARE @baseline bigint = (SELECT COUNT_BIG(*) FROM [yys].[AuditEvent] WHERE [Entity] = N'LeaveRequest');
DECLARE @ids TABLE ([Id] int PRIMARY KEY, [Reason] nvarchar(240));

-- Dört taslak, tek INSERT. Her kayıt için bir iz oluşur.
INSERT [yys].[LeaveRequest] ([StayId], [StartAt], [EndAt], [Reason])
OUTPUT inserted.[Id], inserted.[Reason] INTO @ids
SELECT @stay, DATEADD(day, [i], @day), DATEADD(day, [i] + 1, @day), [gerekçe]
FROM (VALUES (0,N'Gezi'), (2,N'Aile'), (4,N'Sınav'), (6,N'Konferans')) AS v([i], [gerekçe]);
IF (SELECT COUNT(*) FROM [yys].[LeaveRequest] WHERE [StayId] = @stay AND [Status] = N'Taslak') <> 4
   OR EXISTS (SELECT 1 FROM @ids AS i WHERE
       (SELECT COUNT(*) FROM [yys].[AuditEvent] WHERE [Entity] = N'LeaveRequest' AND [RecordId] = i.[Id]) <> 1)
    THROW 51930, N'Çoklu INSERT ve iz sayısı uyuşmuyor.', 1;

-- İki karar, ardından değer değiştirmeyen ve hiç satır bulmayan ifadeler.
UPDATE [yys].[LeaveRequest] SET [Status] = N'Bekliyor'
WHERE [StayId] = @stay AND [Reason] IN (N'Gezi', N'Aile');
UPDATE [yys].[LeaveRequest] SET [Status] = [Status] WHERE [StayId] = @stay;
UPDATE [yys].[LeaveRequest] SET [Status] = N'Bekliyor' WHERE 1 = 0;
DELETE FROM [yys].[LeaveRequest] WHERE 1 = 0;
IF (SELECT COUNT(*) FROM [yys].[LeaveRequest] WHERE [StayId] = @stay AND [Status] = N'Bekliyor') <> 2
   OR (SELECT COUNT_BIG(*) FROM [yys].[AuditEvent] WHERE [Entity] = N'LeaveRequest') <> @baseline + 6
    THROW 51930, N'Değişmeyen satırlar fazladan iz üretti veya iki karar işlenmedi.', 2;

-- Her ifadede bir geçerli, bir geçersiz satır var. Hiçbiri kalıcı olmamalı.
BEGIN TRY
    INSERT [yys].[LeaveRequest] ([StayId], [StartAt], [EndAt], [Reason], [Status])
    VALUES (@stay, DATEADD(day,8,@day), DATEADD(day,9,@day), N'Etkinlik', N'Taslak'),
           (@stay, DATEADD(day,10,@day), DATEADD(day,11,@day), N'Yolculuk', N'Onaylandı');
    THROW 51930, N'Taslak dışında ilk durum kabul edildi.', 3;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51009 THROW;
    PRINT CONCAT(N'TR01 • Karma INSERT reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
BEGIN TRY
    UPDATE [yys].[LeaveRequest] SET [Status] = N'Onaylandı'
    WHERE [StayId] = @stay AND [Reason] IN (N'Gezi', N'Sınav');
    THROW 51930, N'Taslak doğrudan onaylandı.', 4;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51009 THROW;
    PRINT CONCAT(N'TR01 • Karma UPDATE reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
BEGIN TRY
    DELETE FROM [yys].[LeaveRequest] WHERE [StayId] = @stay AND [Reason] IN (N'Gezi', N'Sınav');
    THROW 51930, N'Bekleyen başvuru silindi.', 5;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() <> 51009 THROW;
    PRINT CONCAT(N'TR01 • Karma DELETE reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
IF (SELECT COUNT_BIG(*) FROM [yys].[AuditEvent] WHERE [Entity] = N'LeaveRequest') <> @baseline + 6
   OR (SELECT COUNT(*) FROM [yys].[LeaveRequest] WHERE [StayId] = @stay) <> 4
   OR EXISTS (
       SELECT [Id], CASE WHEN [Reason] IN (N'Gezi', N'Aile') THEN N'Bekliyor' ELSE N'Taslak' END FROM @ids
       EXCEPT SELECT [Id], [Status] FROM [yys].[LeaveRequest] WHERE [StayId] = @stay
   )
    THROW 51930, N'Reddedilen ifadelerden satır değişikliği veya iz kaldı.', 6;

-- İki taslağı tek DELETE ile sil. Silinenler dahil her başvurunun iki izi olmalı.
DELETE FROM [yys].[LeaveRequest] WHERE [StayId] = @stay AND [Status] = N'Taslak';
IF (SELECT COUNT(*) FROM [yys].[LeaveRequest] WHERE [StayId] = @stay) <> 2
   OR (SELECT COUNT_BIG(*) FROM [yys].[AuditEvent] WHERE [Entity] = N'LeaveRequest') <> @baseline + 8
   OR EXISTS (SELECT 1 FROM @ids AS i WHERE
       (SELECT COUNT(*) FROM [yys].[AuditEvent] WHERE [Entity] = N'LeaveRequest' AND [RecordId] = i.[Id]) <> 2)
    THROW 51930, N'İki taslağın silinmesi veya değişiklik geçmişi eksik.', 7;
SELECT N'TR01' AS [Test], e.[Action], COUNT(*) AS [İz sayısı]
FROM [yys].[AuditEvent] e JOIN @ids i ON i.[Id] = e.[RecordId]
WHERE e.[Entity] = N'LeaveRequest' GROUP BY e.[Action] ORDER BY e.[Action];
