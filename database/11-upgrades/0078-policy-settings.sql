CREATE OR ALTER PROCEDURE yys.usp_ResidencePolicy
AS
BEGIN
 SET NOCOUNT ON;
 IF NOT EXISTS(SELECT 1 FROM yys.ActiveSession() WHERE [Role]=N'Yönetici')
    THROW 51015,N'Yurt müdürü yetkisi gerekli.',1;
 SELECT AdmissionFee,CONVERT(int,DueDays) DueDays,CONVERT(int,MaxLeaveDays) MaxLeaveDays,[Version]
 FROM yys.ResidencePolicy WHERE Id=1;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_SaveResidencePolicy
 @AdmissionFee decimal(12,2),@DueDays int,@MaxLeaveDays int,@Version binary(8)
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @actor int,@lock int;
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  EXEC yys.usp_RequireWrite N'Yönetim',@actor OUTPUT;
  IF @AdmissionFee IS NULL OR @AdmissionFee<=0 OR @DueDays IS NULL OR @DueDays NOT BETWEEN 0 AND 365
     OR @MaxLeaveDays IS NULL OR @MaxLeaveDays NOT BETWEEN 1 AND 365
     THROW 51004,N'Ücret ve gün sınırlarını kontrol edin.',1;
  IF NOT EXISTS(SELECT 1 FROM yys.ResidencePolicy WITH(UPDLOCK,HOLDLOCK) WHERE Id=1 AND [Version]=@Version)
     THROW 51003,N'Ayarlar değişti. Yeniden yükleyin.',1;
  UPDATE yys.ResidencePolicy SET AdmissionFee=@AdmissionFee,DueDays=@DueDays,MaxLeaveDays=@MaxLeaveDays
  WHERE Id=1 AND (AdmissionFee<>@AdmissionFee OR DueDays<>@DueDays OR MaxLeaveDays<>@MaxLeaveDays);
  IF @@ROWCOUNT=1 INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
     VALUES(@actor,N'ResidencePolicy',1,N'Güncelleme');
  EXEC yys.usp_ResidencePolicy;
  COMMIT;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
