CREATE OR ALTER PROCEDURE yys.usp_Leave
 @StayId int, @StartAt datetime2(3), @EndAt datetime2(3), @Reason nvarchar(240)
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
  IF NOT EXISTS(SELECT 1 FROM yys.Stay WHERE Id=@StayId AND EndAt IS NULL AND StartAt<=@StartAt) THROW 51004,N'Konaklama tarihini kontrol edin.',1;
  INSERT yys.LeaveRequest(StayId,StartAt,EndAt,Reason) VALUES(@StayId,@StartAt,@EndAt,@Reason);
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
CREATE OR ALTER PROCEDURE yys.usp_Decide
 @Id int, @Status nvarchar(16), @Version binary(8)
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
  IF NOT EXISTS(SELECT 1 FROM yys.LeaveRequest WHERE Id=@Id) THROW 51001,N'İzin yok.',1;
  UPDATE yys.LeaveRequest SET [Status]=@Status WHERE Id=@Id AND [Version]=@Version AND [Status]<>@Status;
  IF @@ROWCOUNT<>1 THROW 51003,N'İzin güncel değil.',1;
  SET @Result=@Id;
  COMMIT;
  SELECT @Result AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_DeleteLeaveDraft
 @Id int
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
  DELETE yys.LeaveRequest WHERE Id=@Id AND [Status]=N'Taslak';
  IF @@ROWCOUNT<>1 THROW 51009,N'Yalnızca taslak silinebilir.',1;
  SET @Result=@Id;
  COMMIT;
  SELECT @Result AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Gate
 @StayId int, @Direction nvarchar(8)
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
  IF NOT EXISTS(SELECT 1 FROM yys.Stay WHERE Id=@StayId AND EndAt IS NULL) THROW 51004,N'Açık konaklama bulunamadı.',1;
  IF COALESCE((SELECT TOP(1) Direction FROM yys.GateEvent WHERE StayId=@StayId ORDER BY EventAt DESC),N'Giriş')=@Direction THROW 51013,N'Aynı yönde iki geçiş yapılamaz.',1;
  INSERT yys.GateEvent(StayId,Direction,EventAt) VALUES(@StayId,@Direction,@now);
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
