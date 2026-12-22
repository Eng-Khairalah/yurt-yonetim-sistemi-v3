CREATE OR ALTER PROCEDURE yys.usp_TransferBed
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
CREATE OR ALTER TRIGGER yys.tr_MoveCheckout ON yys.Stay AFTER UPDATE AS
BEGIN
 SET NOCOUNT ON;
 UPDATE m SET [Status]=N'Geçersiz',ClosedBy=TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')),ClosedAt=yys.LocalNow(),
    DecisionReason=N'Konaklama kapandı.'
 FROM yys.MoveRequest m JOIN yys.Placement p ON p.Id=m.PlacementId
 JOIN inserted i ON i.Id=p.StayId WHERE i.EndAt IS NOT NULL AND m.ClosedAt IS NULL;
END;
GO
CREATE OR ALTER TRIGGER yys.tr_MoveNotice ON yys.MoveRequest AFTER INSERT,UPDATE AS
BEGIN
 SET NOCOUNT ON;
 INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
 SELECT COALESCE(i.ClosedBy,i.AccountId),N'MoveRequest',i.Id,i.[Status] FROM inserted i;
 INSERT yys.Notification(AccountId,StudentId,StaffId,BlockId,Topic,Message,CreatedAt)
 SELECT a.Id,a.StudentId,a.StaffId,a.BlockId,N'Taşıma',CONCAT(N'Yatak değişikliği #',i.Id,N' · ',i.[Status]),yys.LocalNow()
 FROM inserted i JOIN yys.Placement p ON p.Id=i.PlacementId JOIN yys.Stay s ON s.Id=p.StayId
 JOIN yys.vBeds src ON src.BedId=p.BedId JOIN yys.vBeds dst ON dst.BedId=i.BedId
 JOIN yys.vActiveIdentity a ON a.StudentId=s.StudentId OR (i.ClosedAt IS NULL AND
   (a.[Role]=N'Yönetici' OR (a.CanDecideMove=1 AND a.BlockId=src.BlockId AND a.BlockId=dst.BlockId)));
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Move
 @Action nvarchar(20),@Id int=NULL,@Version binary(8)=NULL,@PlacementId int=NULL,@BedId int=NULL,@Reason nvarchar(400)
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@actor int,@student int,@src int,@dst int,@stay int,@new int,@now datetime2(3),@current binary(8);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  IF @Action IS NULL OR NULLIF(LTRIM(RTRIM(@Reason)),N'') IS NULL THROW 51004,N'Gerekçe gerekli.',1;
  SET @now=yys.LocalNow();
  IF @Id IS NOT NULL
  BEGIN
   IF @PlacementId IS NOT NULL OR @BedId IS NOT NULL OR @Action NOT IN(N'Geri çekildi',N'Onaylandı',N'Reddedildi')
      THROW 51004,N'Geçersiz karar.',1;
   SELECT @PlacementId=PlacementId,@BedId=BedId,@current=[Version] FROM yys.MoveRequest WITH(UPDLOCK,HOLDLOCK)
   WHERE Id=@Id AND ClosedAt IS NULL;
  END;
  SELECT @student=StudentId,@src=BlockId,@stay=StayId FROM yys.vBeds WHERE PlacementId=@PlacementId;
  SELECT @dst=BlockId FROM yys.vBeds WHERE BedId=@BedId;
  IF @stay IS NULL OR @dst IS NULL THROW 51003,N'Güncel yerleştirme gerekli.',1;
  IF @Action IN(N'Gönder',N'Geri çekildi')
   EXEC yys.usp_RequireWrite N'Öğrenci',@actor OUTPUT,@TargetStudentId=@student;
  ELSE EXEC yys.usp_RequireWrite N'Taşıma kararı',@actor OUTPUT,@TargetBlockId=@src,@DestinationBlockId=@dst;
  IF @Action IN(N'Gönder',N'Onaylandı') AND NOT EXISTS(SELECT 1 FROM yys.vBeds WHERE BedId=@BedId AND [State]=N'Boş')
    THROW 51005,N'Yatak uygun değil.',1;
  IF @Id IS NULL
  BEGIN
   IF @Action<>N'Gönder' OR @Version IS NOT NULL THROW 51004,N'Geçersiz talep.',1;
   INSERT yys.MoveRequest(PlacementId,BedId,AccountId,Reason,RequestedAt) VALUES(@PlacementId,@BedId,@actor,@Reason,@now);
   SET @Id=SCOPE_IDENTITY();
  END
  ELSE
  BEGIN
   IF @Version IS NULL OR @Version<>@current THROW 51003,N'Talep değişti.',1;
   IF @Action=N'Onaylandı'
   BEGIN
    UPDATE yys.Placement SET EndAt=@now WHERE Id=@PlacementId AND EndAt IS NULL;
    IF @@ROWCOUNT<>1 THROW 51003,N'Yerleştirme değişti.',1;
    INSERT yys.Placement(StayId,BedId,StartAt) VALUES(@stay,@BedId,@now);
    SET @new=SCOPE_IDENTITY();
   END;
   UPDATE yys.MoveRequest SET [Status]=@Action,ClosedBy=@actor,ClosedAt=@now,DecisionReason=@Reason,NewPlacementId=@new WHERE Id=@Id;
  END;
  COMMIT;
  SELECT @Id AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
