CREATE OR ALTER PROCEDURE yys.usp_ChangeOwnPassword @PasswordHash nvarchar(512)
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int;
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  DECLARE @Id int;
  SELECT @Id=Id FROM yys.ActiveSession();
  IF @Id IS NULL THROW 51015,N'Oturum değişti. Yeniden giriş yapın.',1;
  IF NULLIF(LTRIM(RTRIM(@PasswordHash)),N'') IS NULL THROW 51004,N'Parola özeti gerekli.',1;
  UPDATE a SET PasswordHash=@PasswordHash
  FROM yys.Account a JOIN yys.ActiveSession() s ON a.Id=s.Id AND a.[Version]=s.[Version]
  WHERE a.Id=@Id AND CONVERT(varbinary(1024),a.PasswordHash)<>CONVERT(varbinary(1024),@PasswordHash);
  IF @@ROWCOUNT<>1 THROW 51003,N'Hesap değişti.',1;
  COMMIT;
  SELECT @Id AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
