-- Eski görevler ve bina seçilmemiş genel görevler yerinde kalır.
ALTER TABLE yys.StaffDuty ADD BlockId int NULL,CancelledAt datetime2(3) NULL,
 CancelledBy int NULL,CancelReason nvarchar(240) NULL,PreviousId int NULL,[Version] rowversion NOT NULL;
GO
ALTER TABLE yys.StaffDuty WITH CHECK ADD
 CONSTRAINT FK_StaffDuty_Block FOREIGN KEY(BlockId) REFERENCES yys.[Block](Id),
 CONSTRAINT FK_StaffDuty_Actor FOREIGN KEY(CancelledBy) REFERENCES yys.Account(Id),
 CONSTRAINT FK_StaffDuty_Previous FOREIGN KEY(PreviousId) REFERENCES yys.StaffDuty(Id),
 CONSTRAINT CK_StaffDuty_Cancellation CHECK (
 (CancelledAt IS NULL AND CancelledBy IS NULL AND CancelReason IS NULL) OR
 (CancelledAt IS NOT NULL AND CancelledAt<StartAt AND CancelledBy IS NOT NULL AND
 CancelReason IS NOT NULL AND LEN(LTRIM(RTRIM(CancelReason)))>0));
CREATE UNIQUE INDEX UX_StaffDuty_Live ON yys.StaffDuty(StaffId,StartAt) WHERE CancelledAt IS NULL;
CREATE UNIQUE INDEX UX_StaffDuty_Previous ON yys.StaffDuty(PreviousId) WHERE PreviousId IS NOT NULL;
ALTER TABLE yys.StaffDuty DROP CONSTRAINT UQ_StaffDuty_1;
GO
CREATE OR ALTER TRIGGER yys.tr_StaffDuty ON yys.StaffDuty AFTER INSERT,UPDATE,DELETE AS
BEGIN
 SET NOCOUNT ON;
 IF EXISTS(SELECT 1 FROM deleted)
 BEGIN
  IF UPDATE(StaffId) OR UPDATE(DutyId) OR UPDATE(BlockId) OR UPDATE(StartAt) OR UPDATE(EndAt) OR UPDATE(PreviousId)
   OR EXISTS(SELECT 1 FROM deleted d LEFT JOIN inserted i ON i.Id=d.Id
     WHERE d.CancelledAt IS NOT NULL OR i.CancelledAt IS NULL OR d.StartAt<=yys.LocalNow())
   THROW 51009,N'Yalnız ileri tarihli görev iptal edilebilir.',1;
 END
 ELSE IF EXISTS(SELECT 1 FROM inserted i LEFT JOIN yys.StaffDuty p ON p.Id=i.PreviousId
    WHERE i.CancelledAt IS NOT NULL OR (i.PreviousId IS NOT NULL AND p.CancelledAt IS NULL))
   THROW 51009,N'Görev geçmişi geçersiz.',1;
 IF EXISTS(SELECT 1 FROM inserted i JOIN yys.StaffDuty x WITH(UPDLOCK,HOLDLOCK)
    ON x.StaffId=i.StaffId AND x.Id<>i.Id
    WHERE i.CancelledAt IS NULL AND x.CancelledAt IS NULL AND i.StartAt<x.EndAt AND x.StartAt<i.EndAt)
    THROW 51007,N'Personelin bu aralıkta başka bir görevi var.',1;
 INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
 SELECT TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')),N'StaffDuty',Id,
 CASE WHEN CancelledAt IS NULL THEN N'INSERT' ELSE N'CANCEL' END FROM inserted;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Assign
 @StaffId int=NULL,@DutyId int=NULL,@StartAt datetime2(3)=NULL,@EndAt datetime2(3)=NULL,
 @BlockId int=NULL,@Id int=NULL,@Version binary(8)=NULL,@Reason nvarchar(240)=NULL,@Cancel bit=0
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
   SELECT @current=[Version] FROM yys.StaffDuty WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id AND CancelledAt IS NULL;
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
   IF EXISTS(SELECT 1 FROM yys.StaffDuty WITH(UPDLOCK,HOLDLOCK) WHERE StaffId=@StaffId
      AND CancelledAt IS NULL AND StartAt<@EndAt AND EndAt>@StartAt) THROW 51007,N'Görevler çakışıyor.',1;
   INSERT yys.StaffDuty(StaffId,DutyId,StartAt,EndAt,BlockId,PreviousId)
   VALUES(@StaffId,@DutyId,@StartAt,@EndAt,@BlockId,@previous);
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
