-- TX1. Test bağlantısında bir defalık hata, yalnız bu oturumun yeni yerleştirmesinde.
IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]_%' OR @@TRANCOUNT<>0 OR NOT EXISTS (
 SELECT 1 FROM sys.extended_properties WHERE class=0 AND name=N'YYS.Project'
 AND CONVERT(nvarchar(128),value)=N'yurt-v3:67ac3c4d:'+DB_NAME()
) THROW 51980,N'Yalıtılmış test veritabanı gerekli.',1;
SET NOCOUNT ON;
DECLARE @student int,@actor int,@v binary(8),@placement int,@bed int,@stay int,@admin int,@av binary(8);
SELECT TOP(1) @student=a.StudentId,@actor=a.Id,@v=a.[Version],@placement=b.PlacementId,@stay=b.StayId
 FROM yys.vActiveIdentity a JOIN yys.vBeds b ON b.StudentId=a.StudentId
 WHERE a.[Role]=N'Öğrenci' AND NOT EXISTS(SELECT 1 FROM yys.MoveRequest WHERE PlacementId=b.PlacementId AND ClosedAt IS NULL)
 ORDER BY a.Id;
SELECT TOP(1) @admin=Id,@av=[Version] FROM yys.vActiveIdentity WHERE [Role]=N'Yönetici' ORDER BY Id;
SELECT TOP(1) @bed=BedId FROM yys.vBeds WHERE [State]=N'Boş' ORDER BY BedId DESC;
IF @actor IS NULL OR @bed IS NULL OR @admin IS NULL THROW 51980,N'Örnek veri gerekli.',2;
EXEC sys.sp_set_session_context N'AccountId',@actor;
EXEC sys.sp_set_session_context N'AccountVersion',@v;
EXEC yys.usp_Move @Action=N'Gönder',@PlacementId=@placement,@BedId=@bed,@Reason=N'TX1';
DECLARE @id int,@version binary(8);
SELECT @id=Id,@version=[Version] FROM yys.MoveRequest WHERE PlacementId=@placement AND ClosedAt IS NULL;
EXEC sys.sp_set_session_context N'AccountId',@admin;
EXEC sys.sp_set_session_context N'AccountVersion',@av;
DECLARE @audit bigint=(SELECT COUNT_BIG(*) FROM yys.AuditEvent),@notes bigint=(SELECT COUNT_BIG(*) FROM yys.Notification),
 @count bigint=(SELECT COUNT_BIG(*) FROM yys.Placement WHERE StayId=@stay);
IF OBJECT_ID(N'yys.tr_TestMoveRollback') IS NOT NULL THROW 51980,N'Önceden var olan nesneye dokunulmadı.',3;
EXEC(N'CREATE TRIGGER yys.tr_TestMoveRollback ON yys.Placement AFTER INSERT AS
 BEGIN IF SESSION_CONTEXT(N''MoveTest'') IS NOT NULL AND EXISTS(
 SELECT 1 FROM yys.Placement WHERE Id=TRY_CONVERT(int,SESSION_CONTEXT(N''MoveTest'')) AND EndAt IS NOT NULL)
 THROW 51981,N''Kontrollü yerleştirme hatası'',1; END;');
BEGIN TRY
 EXEC sys.sp_set_session_context N'MoveTest',@placement;
 EXEC yys.usp_Move @Action=N'Onaylandı',@Id=@id,@Version=@version,@Reason=N'TX1';
 THROW 51980,N'Hata üretilmedi.',4;
END TRY
BEGIN CATCH
 DECLARE @leaked int=@@TRANCOUNT;
 IF XACT_STATE()<>0 ROLLBACK;
 DROP TRIGGER yys.tr_TestMoveRollback;
 IF ERROR_NUMBER()<>51981 OR @leaked<>0 THROW;
END CATCH;
IF NOT EXISTS(SELECT 1 FROM yys.Placement WHERE Id=@placement AND EndAt IS NULL)
 OR NOT EXISTS(SELECT 1 FROM yys.MoveRequest WHERE Id=@id AND [Version]=@version AND ClosedAt IS NULL)
 OR (SELECT COUNT_BIG(*) FROM yys.Placement WHERE StayId=@stay)<>@count
 OR (SELECT COUNT_BIG(*) FROM yys.Notification)<>@notes
 OR (SELECT COUNT_BIG(*) FROM yys.AuditEvent)<>@audit
 THROW 51980,N'Taşıma geri alınamadı.',5;
EXEC yys.usp_Move @Action=N'Reddedildi',@Id=@id,@Version=@version,@Reason=N'TX1 tamamlandı';
PRINT N'TX1 • Yerleştirme, talep, işlem izi ve bildirim sayısı korundu.';
