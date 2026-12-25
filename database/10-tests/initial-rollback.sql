IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]%' OR @@TRANCOUNT<>0
 OR NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE class=0 AND name=N'YYS.Project'
 AND CONVERT(nvarchar(128),value)=N'yurt-v3:67ac3c4d:'+DB_NAME())
 THROW 51940,N'Yalıtılmış hedef gerekli.',1;
DECLARE @id int,@v binary(8),@block int=(SELECT MIN(Id) FROM yys.Block),
 @tag nvarchar(12)=LEFT(CONVERT(nvarchar(36),NEWID()),12);
SELECT TOP(1) @id=Id,@v=[Version] FROM yys.Account WHERE Enabled=1 AND [Role]=N'Yönetici' ORDER BY Id;
IF @id IS NULL OR @block IS NULL THROW 51940,N'Yönetici ve bina gerekli.',1;
EXEC sys.sp_set_session_context @key=N'AccountId',@value=@id;
EXEC sys.sp_set_session_context @key=N'AccountVersion',@value=@v;
DECLARE @audit bigint=(SELECT COUNT_BIG(*) FROM yys.AuditEvent),
 @beds int=(SELECT COUNT(*) FROM yys.Bed),@failed bit=0;
DECLARE @ddl nvarchar(400)=CONCAT(N'ALTER TABLE yys.Bed WITH CHECK ADD CONSTRAINT CK_TestInitialBed
 CHECK(RoomId<=',(SELECT MAX(Id) FROM yys.Room),N' OR Code<>N''3'');');
EXEC sys.sp_executesql @ddl;
BEGIN TRY
 EXEC yys.usp_Room @block,@tag,@InitialCapacity=4;
END TRY
BEGIN CATCH
 IF ERROR_NUMBER()=547 AND ERROR_MESSAGE() LIKE N'%CK_TestInitialBed%' SET @failed=1;
END CATCH;
ALTER TABLE yys.Bed DROP CONSTRAINT CK_TestInitialBed;
IF @failed=0 OR @@TRANCOUNT<>0 OR XACT_STATE()<>0
 THROW 51940,N'Beklenen kısıt hatası ve işlem sonu görülmedi.',2;
IF EXISTS(SELECT 1 FROM yys.Room WHERE BlockId=@block AND Number=@tag)
 OR @audit<>(SELECT COUNT_BIG(*) FROM yys.AuditEvent) OR @beds<>(SELECT COUNT(*) FROM yys.Bed)
 THROW 51940,N'Yatak hatası oda işlemini geri almadı.',1;
PRINT N'FUNC-002 üçüncü yatak reddi, oda, yataklar ve işlem izi geri alındı.';
