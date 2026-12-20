CREATE OR ALTER PROCEDURE yys.usp_CheckIn
 @StudentId int, @BedId int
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
  IF NOT EXISTS(SELECT 1 FROM yys.Student WHERE Id=@StudentId) THROW 51001,N'Öğrenci bulunamadı.',1;
  IF EXISTS(SELECT 1 FROM yys.Stay WITH(UPDLOCK,HOLDLOCK) WHERE StudentId=@StudentId AND EndAt IS NULL) THROW 51002,N'Öğrencinin açık konaklaması var.',1;
  IF NOT EXISTS(SELECT 1 FROM yys.vBeds WHERE BedId=@BedId AND [State]=N'Boş') THROW 51005,N'Bu yatak az önce doldu. Lütfen başka bir yatak seçin.',1;
  INSERT yys.Stay(StudentId,StartAt) VALUES(@StudentId,@now);
  SET @Result=SCOPE_IDENTITY();
  INSERT yys.Placement(StayId,BedId,StartAt) VALUES(@Result,@BedId,@now);
  COMMIT;
  SELECT @Result AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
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
CREATE OR ALTER PROCEDURE yys.usp_CheckOut
 @StayId int, @ConfirmDebt bit=0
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
  IF NOT EXISTS(SELECT 1 FROM yys.Stay WITH(UPDLOCK,HOLDLOCK) WHERE Id=@StayId AND EndAt IS NULL) THROW 51003,N'Konaklama kapalı.',1;
  IF ISNULL(@ConfirmDebt,0)=0 AND EXISTS(SELECT 1 FROM yys.vBalances WHERE StayId=@StayId AND Balance>0) THROW 51006,N'Ödenmemiş borcu onaylayın.',1;
  UPDATE yys.Placement SET EndAt=@now WHERE StayId=@StayId AND EndAt IS NULL;
  IF @@ROWCOUNT<>1 THROW 51002,N'Açık yerleştirme yok.',1;
  UPDATE yys.Stay SET EndAt=@now WHERE Id=@StayId;
  SET @Result=@StayId;
  COMMIT;
  SELECT @Result AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Availability @BlockId int=NULL AS
 SELECT * FROM yys.vBeds WHERE [State]=N'Boş' AND (@BlockId IS NULL OR BlockId=@BlockId) ORDER BY Label;
GO
CREATE OR ALTER PROCEDURE yys.usp_Report @AsOf date, @BlockId int=NULL AS
 SELECT b.Code AS Bina,r.[Number] AS Oda, COUNT(p.Id) AS KalanOgrenci
 FROM yys.Block b JOIN yys.Room r ON r.BlockId=b.Id LEFT JOIN yys.Bed d ON d.RoomId=r.Id
 LEFT JOIN yys.Placement p ON p.BedId=d.Id AND p.StartAt<DATEADD(day,1,@AsOf) AND (p.EndAt IS NULL OR p.EndAt>=DATEADD(day,1,@AsOf))
 WHERE (@BlockId IS NULL OR b.Id=@BlockId) GROUP BY b.Code,r.[Number] ORDER BY b.Code,r.[Number];
