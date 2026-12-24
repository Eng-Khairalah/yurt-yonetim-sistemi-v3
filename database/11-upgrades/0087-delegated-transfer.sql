CREATE OR ALTER PROCEDURE yys.usp_BlockTargets @PlacementId int
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @block int=(SELECT BlockId FROM yys.ActiveSession() WHERE [Role]=N'Bina Müdürü' AND CanDecideMove=1);
 IF @block IS NULL OR NOT EXISTS(SELECT 1 FROM yys.vBeds WHERE PlacementId=@PlacementId AND BlockId=@block)
   THROW 51015,N'Bu yerleşim için yetkiniz yok.',1;
 SELECT BedId,Label FROM yys.vBeds WHERE BlockId=@block AND [State]=N'Boş' ORDER BY Label,BedId;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_BlockTransfer
 @PlacementId int, @BedId int
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@Result int,@now datetime2(3);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  DECLARE @block int,@target int,@actor int;
  SELECT @block=BlockId FROM yys.vBeds WHERE PlacementId=@PlacementId;
  SELECT @target=BlockId FROM yys.vBeds WHERE BedId=@BedId;
  IF @block IS NULL OR @target IS NULL OR @block<>@target THROW 51015,N'Yalnız bina içinde taşıma yapılabilir.',1;
  EXEC yys.usp_RequireWrite N'Taşıma kararı',@actor OUTPUT,@TargetBlockId=@block,@DestinationBlockId=@target;
  IF NOT EXISTS(SELECT 1 FROM yys.ActiveSession() WHERE Id=@actor AND [Role]=N'Bina Müdürü' AND CanDecideMove=1 AND BlockId=@block)
     THROW 51015,N'Taşıma yetkisi gerekli.',1;
  SET @now=yys.LocalNow();
  DECLARE @stay int,@old int;
  SELECT @stay=StayId,@old=BedId FROM yys.Placement WITH(UPDLOCK,HOLDLOCK) WHERE Id=@PlacementId AND EndAt IS NULL;
  IF @stay IS NULL THROW 51003,N'Yerleştirme güncel değil.',1;
  IF @old=@BedId THROW 51002,N'Başka bir yatak seçin.',1;
  IF NOT EXISTS(SELECT 1 FROM yys.vBeds WHERE BedId=@BedId AND [State]=N'Boş') THROW 51005,N'Bu yatak az önce doldu. Lütfen başka bir yatak seçin.',1;
  UPDATE yys.MoveRequest SET [Status]=N'Geçersiz',ClosedBy=TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')),ClosedAt=@now,
    DecisionReason=N'Yerleştirme başka bir işlemle değişti.' WHERE PlacementId=@PlacementId AND ClosedAt IS NULL;
  UPDATE yys.Placement SET EndAt=@now WHERE Id=@PlacementId;
  INSERT yys.Placement(StayId,BedId,StartAt) VALUES(@stay,@BedId,@now);
  SET @Result=SCOPE_IDENTITY();
  COMMIT;
  SELECT @Result AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
