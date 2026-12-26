-- Eski satırlar bağımsız görevlendirme olarak korunur. Vardiya yalnız bağlı olduğu atamanın süresinde geçerlidir.
ALTER TABLE yys.StaffDuty ADD AssignmentId int NULL;
GO
ALTER TABLE yys.StaffDuty WITH CHECK ADD CONSTRAINT FK_StaffDuty_Assignment FOREIGN KEY(AssignmentId) REFERENCES yys.StaffDuty(Id);
CREATE UNIQUE INDEX UX_StaffDuty_Live ON yys.StaffDuty(StaffId,StartAt,AssignmentId) WHERE CancelledAt IS NULL WITH(DROP_EXISTING=ON);
GO
CREATE OR ALTER TRIGGER yys.tr_StaffDuty ON yys.StaffDuty AFTER INSERT,UPDATE,DELETE AS
BEGIN
 SET NOCOUNT ON;
 IF EXISTS(SELECT 1 FROM deleted)
 BEGIN
  IF UPDATE(AssignmentId) OR UPDATE(StaffId) OR UPDATE(DutyId) OR UPDATE(BlockId) OR UPDATE(StartAt) OR UPDATE(EndAt) OR UPDATE(PreviousId)
   OR EXISTS(SELECT 1 FROM deleted d LEFT JOIN inserted i ON i.Id=d.Id
     WHERE d.CancelledAt IS NOT NULL OR i.CancelledAt IS NULL OR d.StartAt<=yys.LocalNow())
   THROW 51009,N'Yalnız ileri tarihli görev iptal edilebilir.',1;
 END
 ELSE IF EXISTS(SELECT 1 FROM inserted i LEFT JOIN yys.StaffDuty p ON p.Id=i.PreviousId
    WHERE i.CancelledAt IS NOT NULL OR (i.PreviousId IS NOT NULL AND p.CancelledAt IS NULL))
   THROW 51009,N'Görev geçmişi geçersiz.',1;
 IF EXISTS(SELECT 1 FROM inserted i JOIN yys.StaffDuty x WITH(UPDLOCK,HOLDLOCK)
    ON x.StaffId=i.StaffId AND ((i.AssignmentId IS NULL AND x.AssignmentId IS NULL) OR (i.AssignmentId IS NOT NULL AND x.AssignmentId IS NOT NULL)) AND x.Id<>i.Id
    WHERE i.CancelledAt IS NULL AND x.CancelledAt IS NULL AND i.StartAt<x.EndAt AND x.StartAt<i.EndAt)
    THROW 51007,N'Personelin bu aralıkta başka bir görevi var.',1;
 IF EXISTS(SELECT 1 FROM inserted i WHERE i.AssignmentId IS NOT NULL AND i.CancelledAt IS NULL AND NOT EXISTS(
   SELECT 1 FROM yys.StaffDuty a WITH(UPDLOCK,HOLDLOCK) WHERE a.Id=i.AssignmentId AND a.AssignmentId IS NULL
    AND a.CancelledAt IS NULL AND a.StaffId=i.StaffId AND a.BlockId=i.BlockId AND a.StartAt<=i.StartAt AND a.EndAt>=i.EndAt))
   THROW 51040,N'Vardiya görevlendirme sınırını aşıyor.',1;
 IF EXISTS(SELECT 1 FROM inserted i JOIN yys.StaffDuty v ON v.AssignmentId=i.Id WHERE i.CancelledAt IS NOT NULL AND v.CancelledAt IS NULL)
   THROW 51041,N'Önce bağlı vardiyaları iptal edin.',1;
 INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
 SELECT TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')),N'StaffDuty',Id,
 CASE WHEN CancelledAt IS NULL THEN N'INSERT' ELSE N'CANCEL' END FROM inserted;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Assign
 @StaffId int=NULL,@DutyId int=NULL,@StartAt datetime2(3)=NULL,@EndAt datetime2(3)=NULL,
 @BlockId int=NULL,@Id int=NULL,@Version binary(8)=NULL,@Reason nvarchar(240)=NULL,@Cancel bit=0,@Shift bit=0
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@actor int,@now datetime2(3),@current binary(8);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SET @now=yys.LocalNow();
  EXEC yys.usp_RequireWrite N'Yönetim',@actor OUTPUT;
  IF @Cancel IS NULL THROW 51004,N'İşlem seçin.',1;
  DECLARE @previous int=@Id;
  IF @Id IS NOT NULL
  BEGIN
   SELECT @current=[Version],@Shift=IIF(AssignmentId IS NULL,0,1) FROM yys.StaffDuty WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id AND CancelledAt IS NULL;
   IF @current IS NULL OR @Version IS NULL OR @current<>@Version THROW 51003,N'Görev değişti.',1;
   IF NULLIF(LTRIM(RTRIM(@Reason)),N'') IS NULL THROW 51004,N'Gerekçe gerekli.',1;
   IF EXISTS(SELECT 1 FROM yys.StaffDuty WHERE Id=@Id AND StartAt<=@now)
     THROW 51009,N'Başlamış görev değiştirilemez.',1;
   IF @Cancel=0 AND EXISTS(SELECT 1 FROM yys.StaffDuty WHERE Id=@Id AND StaffId=@StaffId AND DutyId=@DutyId
    AND StartAt=@StartAt AND EndAt=@EndAt AND (BlockId=@BlockId OR (BlockId IS NULL AND @BlockId IS NULL)))
     THROW 51004,N'Görev değişmedi.',1;
   UPDATE yys.StaffDuty SET CancelledAt=@now,CancelledBy=@actor,CancelReason=@Reason WHERE Id=@Id;
  END
  ELSE IF @Cancel=1 OR @Version IS NOT NULL OR @Reason IS NOT NULL THROW 51004,N'Görev seçin.',1;
  IF @Cancel=0
  BEGIN
   IF @StartAt IS NULL OR @EndAt IS NULL OR @StartAt>=@EndAt OR (@Id IS NOT NULL AND @StartAt<=@now)
    THROW 51004,N'Görev tarihleri geçersiz.',1;
   DECLARE @assignment int;
   IF @Shift=1
   BEGIN
    SELECT @assignment=Id FROM yys.StaffDuty WITH(UPDLOCK,HOLDLOCK)
    WHERE StaffId=@StaffId AND BlockId=@BlockId AND CancelledAt IS NULL AND AssignmentId IS NULL
     AND StartAt<=@StartAt AND EndAt>=@EndAt;
    IF @assignment IS NULL THROW 51040,N'Görevlendirme dışında.',1;
    DECLARE @conflict nvarchar(128);
    SELECT TOP(1) @conflict=CONCAT(CONVERT(char(10),StartAt,104),N' ',CONVERT(char(5),StartAt,108),N' – ',
     CONVERT(char(10),EndAt,104),N' ',CONVERT(char(5),EndAt,108))
    FROM yys.StaffDuty WITH(UPDLOCK,HOLDLOCK) WHERE StaffId=@StaffId AND BlockId=@BlockId
     AND AssignmentId IS NOT NULL AND CancelledAt IS NULL AND StartAt<@EndAt AND EndAt>@StartAt ORDER BY StartAt;
    IF @conflict IS NOT NULL THROW 51043,@conflict,1;
   END
   ELSE IF EXISTS(SELECT 1 FROM yys.StaffDuty WITH(UPDLOCK,HOLDLOCK) WHERE StaffId=@StaffId AND AssignmentId IS NULL
      AND CancelledAt IS NULL AND StartAt<@EndAt AND EndAt>@StartAt) THROW 51007,N'Görevler çakışıyor.',1;
   INSERT yys.StaffDuty(StaffId,DutyId,StartAt,EndAt,BlockId,PreviousId,AssignmentId)
   VALUES(@StaffId,@DutyId,@StartAt,@EndAt,@BlockId,@previous,@assignment);
   SET @Id=SCOPE_IDENTITY();
  END
  COMMIT;
  SELECT @Id AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_BlockShifts
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @block int=(SELECT BlockId FROM yys.MyBlock(N'Personel')),@now datetime2(3)=yys.LocalNow();
 IF @block IS NULL THROW 51015,N'Personel yetkisi gerekli.',1;
 SELECT a.Id,a.AssignmentId,a.StaffId,a.DutyId,s.Name StaffName,d.Name DutyName,a.StartAt,a.EndAt,a.[Version],
   CONVERT(bit,CASE WHEN a.StartAt>@now THEN 1 ELSE 0 END) Editable
 FROM yys.StaffDuty a JOIN yys.Staff s ON s.Id=a.StaffId JOIN yys.Duty d ON d.Id=a.DutyId
 WHERE a.BlockId=@block AND a.CancelledAt IS NULL AND a.EndAt>@now ORDER BY a.StartAt,a.Id;
 SELECT Id,Name FROM yys.Duty ORDER BY Name,Id;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_BlockShift
 @StaffId int=NULL,@DutyId int=NULL,@StartAt datetime2(3)=NULL,@EndAt datetime2(3)=NULL,
 @Id int=NULL,@Version binary(8)=NULL,@Reason nvarchar(240)=NULL,@Cancel bit=0
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@actor int,@now datetime2(3),@current binary(8);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SET @now=yys.LocalNow();
  DECLARE @BlockId int,@Shift bit=1;
  SELECT @BlockId=BlockId,@actor=ActorId FROM yys.MyBlock(N'Personel');
  IF @BlockId IS NULL OR (@Id IS NOT NULL AND NOT EXISTS(
    SELECT 1 FROM yys.StaffDuty WHERE Id=@Id AND BlockId=@BlockId AND AssignmentId IS NOT NULL))
    THROW 51015,N'Bu bina için görev yetkiniz yok.',1;
  IF @Cancel=0 AND NOT EXISTS(SELECT 1 FROM yys.StaffDuty WHERE StaffId=@StaffId AND BlockId=@BlockId
    AND AssignmentId IS NULL AND CancelledAt IS NULL AND EndAt>@now)
    THROW 51042,N'Personelin bu binada görevi yok.',1;
  IF @Cancel IS NULL THROW 51004,N'İşlem seçin.',1;
  DECLARE @previous int=@Id;
  IF @Id IS NOT NULL
  BEGIN
   SELECT @current=[Version] FROM yys.StaffDuty WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id AND CancelledAt IS NULL;
   IF @current IS NULL OR @Version IS NULL OR @current<>@Version THROW 51003,N'Görev değişti.',1;
   IF NULLIF(LTRIM(RTRIM(@Reason)),N'') IS NULL THROW 51004,N'Gerekçe gerekli.',1;
   IF EXISTS(SELECT 1 FROM yys.StaffDuty WHERE Id=@Id AND StartAt<=@now)
     THROW 51009,N'Başlamış görev değiştirilemez.',1;
   IF @Cancel=0 AND EXISTS(SELECT 1 FROM yys.StaffDuty WHERE Id=@Id AND StaffId=@StaffId AND DutyId=@DutyId
    AND StartAt=@StartAt AND EndAt=@EndAt AND BlockId=@BlockId)
     THROW 51004,N'Görev değişmedi.',1;
   UPDATE yys.StaffDuty SET CancelledAt=@now,CancelledBy=@actor,CancelReason=@Reason WHERE Id=@Id;
  END
  ELSE IF @Cancel=1 OR @Version IS NOT NULL OR @Reason IS NOT NULL THROW 51004,N'Görev seçin.',1;
  IF @Cancel=0
  BEGIN
   IF @StartAt<=@now THROW 51044,N'Vardiya ileri tarihli olmalıdır.',1;
   IF @StartAt IS NULL OR @EndAt IS NULL OR @StartAt>=@EndAt OR NOT EXISTS(SELECT 1 FROM yys.Duty WHERE Id=@DutyId)
    THROW 51004,N'Görev tarihleri geçersiz.',1;
   DECLARE @assignment int;
   IF @Shift=1
   BEGIN
    SELECT @assignment=Id FROM yys.StaffDuty WITH(UPDLOCK,HOLDLOCK)
    WHERE StaffId=@StaffId AND BlockId=@BlockId AND CancelledAt IS NULL AND AssignmentId IS NULL
     AND StartAt<=@StartAt AND EndAt>=@EndAt;
    IF @assignment IS NULL THROW 51040,N'Görevlendirme dışında.',1;
    DECLARE @conflict nvarchar(128);
    SELECT TOP(1) @conflict=CONCAT(CONVERT(char(10),StartAt,104),N' ',CONVERT(char(5),StartAt,108),N' – ',
     CONVERT(char(10),EndAt,104),N' ',CONVERT(char(5),EndAt,108))
    FROM yys.StaffDuty WITH(UPDLOCK,HOLDLOCK) WHERE StaffId=@StaffId AND BlockId=@BlockId
     AND AssignmentId IS NOT NULL AND CancelledAt IS NULL AND StartAt<@EndAt AND EndAt>@StartAt ORDER BY StartAt;
    IF @conflict IS NOT NULL THROW 51043,@conflict,1;
   END
   ELSE IF EXISTS(SELECT 1 FROM yys.StaffDuty WITH(UPDLOCK,HOLDLOCK) WHERE StaffId=@StaffId AND AssignmentId IS NULL
      AND CancelledAt IS NULL AND StartAt<@EndAt AND EndAt>@StartAt) THROW 51007,N'Görevler çakışıyor.',1;
   INSERT yys.StaffDuty(StaffId,DutyId,StartAt,EndAt,BlockId,PreviousId,AssignmentId)
   VALUES(@StaffId,@DutyId,@StartAt,@EndAt,@BlockId,@previous,@assignment);
   SET @Id=SCOPE_IDENTITY();
  END
  COMMIT;
  SELECT @Id AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
