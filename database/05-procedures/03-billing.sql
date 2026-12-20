CREATE OR ALTER PROCEDURE yys.usp_Charge
 @StayId int, @FeeTypeId int, @Period date, @DueDate date, @Amount decimal(12,2)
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
  IF NOT EXISTS(SELECT 1 FROM yys.Stay WHERE Id=@StayId AND EOMONTH(@Period)>=CONVERT(date,StartAt) AND @Period<=CONVERT(date,ISNULL(EndAt,@now))) THROW 51004,N'Dönem konaklama dışında.',1;
  IF EXISTS(SELECT 1 FROM yys.Charge WHERE StayId=@StayId AND FeeTypeId=@FeeTypeId AND [Period]=@Period) THROW 51002,N'Dönem zaten borçlandırıldı.',1;
  INSERT yys.Charge(StayId,FeeTypeId,[Period],DueDate,Amount) VALUES(@StayId,@FeeTypeId,@Period,@DueDate,@Amount);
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
CREATE OR ALTER PROCEDURE yys.usp_Payment
 @ChargeId int, @Amount decimal(12,2), @RequestKey uniqueidentifier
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
  IF @ChargeId IS NULL OR @Amount IS NULL OR @RequestKey IS NULL THROW 51004,N'Eksik ödeme.',1;
  SELECT @Result=Id FROM yys.Payment WITH(UPDLOCK,HOLDLOCK) WHERE RequestKey=@RequestKey;
  IF @Result IS NOT NULL
  BEGIN
   IF NOT EXISTS(SELECT 1 FROM yys.Payment WHERE Id=@Result AND ChargeId=@ChargeId AND Amount=@Amount) THROW 51012,N'İstek anahtarı farklı ödeme için kullanıldı.',1;
  END
  ELSE
  BEGIN
   IF NOT EXISTS(SELECT 1 FROM yys.Charge WITH(UPDLOCK,HOLDLOCK) WHERE Id=@ChargeId) THROW 51001,N'Tahakkuk bulunamadı.',1;
   IF @Amount<=0 OR @Amount>(SELECT Balance FROM yys.vBalances WHERE ChargeId=@ChargeId) THROW 51008,N'Tutar kalan borcu aşamaz ve pozitif olmalıdır.',1;
   INSERT yys.Payment(ChargeId,Amount,RequestKey) VALUES(@ChargeId,@Amount,@RequestKey);
   SET @Result=SCOPE_IDENTITY();
  END
  COMMIT;
  SELECT @Result AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Reverse
 @PaymentId int, @Reason nvarchar(240)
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
  IF NOT EXISTS(SELECT 1 FROM yys.Payment WHERE Id=@PaymentId) THROW 51001,N'Makbuz bulunamadı.',1;
  IF EXISTS(SELECT 1 FROM yys.PaymentReversal WITH(UPDLOCK,HOLDLOCK) WHERE PaymentId=@PaymentId) THROW 51002,N'Makbuz zaten iptal edildi.',1;
  INSERT yys.PaymentReversal(PaymentId,Reason) VALUES(@PaymentId,@Reason);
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
