CREATE OR ALTER PROCEDURE yys.usp_BlockShifts
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @block int=(SELECT BlockId FROM yys.MyBlock(N'Personel')),@now datetime2(3)=yys.LocalNow();
 IF @block IS NULL THROW 51015,N'Personel yetkisi gerekli.',1;
 SELECT a.Id,a.StaffId,a.DutyId,s.Name StaffName,d.Name DutyName,a.StartAt,a.EndAt,a.[Version],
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
  DECLARE @BlockId int;
  SELECT @BlockId=BlockId,@actor=ActorId FROM yys.MyBlock(N'Personel');
  IF @BlockId IS NULL OR (@Id IS NOT NULL AND NOT EXISTS(
    SELECT 1 FROM yys.StaffDuty WHERE Id=@Id AND BlockId=@BlockId))
    THROW 51015,N'Bu bina için görev yetkiniz yok.',1;
  IF @Cancel=0 AND NOT EXISTS(SELECT 1 FROM yys.StaffDuty WHERE StaffId=@StaffId AND BlockId=@BlockId
    AND CancelledAt IS NULL AND EndAt>@now)
    THROW 51015,N'Personelin bu binada görevi yok.',1;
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
   IF @StartAt IS NULL OR @EndAt IS NULL OR @StartAt>=@EndAt OR @StartAt<=@now OR NOT EXISTS(SELECT 1 FROM yys.Duty WHERE Id=@DutyId)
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
