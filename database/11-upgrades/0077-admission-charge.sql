-- Yalnız kabul yordamının açık işlemi içinde çalışır. Örnek geçmişe geriye dönük borç yazılmaz.
CREATE OR ALTER PROCEDURE yys.usp_AdmissionCharge @StayId int
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>1 OR APPLOCK_MODE('public','yys:write','Transaction')<>'Exclusive'
    THROW 51011,N'Kabul işlemi gerekli.',1;
 DECLARE @start date,@amount decimal(12,2),@days smallint,@fee int;
 SELECT @start=CONVERT(date,StartAt) FROM yys.Stay WHERE Id=@StayId AND EndAt IS NULL;
 SELECT @amount=AdmissionFee,@days=DueDays FROM yys.ResidencePolicy WITH(HOLDLOCK) WHERE Id=1;
 IF @amount IS NULL OR @start IS NULL THROW 51004,N'Tarife veya konaklama bulunamadı.',1;
 SELECT @fee=Id FROM yys.FeeType WITH(UPDLOCK,HOLDLOCK) WHERE Name=N'Yurt';
 IF @fee IS NULL
 BEGIN
  INSERT yys.FeeType(Name) VALUES(N'Yurt');
  SET @fee=SCOPE_IDENTITY();
 END;
 -- Aynı konaklama, tür ve dönem için tekillik anahtarı son korumadır.
 INSERT yys.Charge(StayId,FeeTypeId,[Period],DueDate,Amount)
 VALUES(@StayId,@fee,DATEFROMPARTS(YEAR(@start),MONTH(@start),1),DATEADD(day,@days,@start),@amount);
END;
GO
DENY EXECUTE ON OBJECT::yys.usp_AdmissionCharge TO YysApp;
GO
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
  EXEC yys.usp_AdmissionCharge @Result;
  COMMIT;
  SELECT @Result AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Admit @Id int,@Version binary(8),@BedId int
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@actor int,@student int,@block int,@stay int,@now datetime2(3);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SELECT @block=BlockId FROM yys.ActiveSession() WHERE [Role]=N'Bina Müdürü';
  IF @block IS NULL THROW 51015,N'Bina müdürü yetkisi gerekli.',1;
  EXEC yys.usp_RequireWrite N'Kayıt',@actor OUTPUT,@TargetBlockId=@block;
  SELECT @student=StudentId FROM yys.Admission WITH(UPDLOCK,HOLDLOCK)
  WHERE Id=@Id AND BlockId=@block AND [Version]=@Version AND ClosedAt IS NULL;
  IF @student IS NULL OR EXISTS(SELECT 1 FROM yys.Stay WITH(UPDLOCK,HOLDLOCK) WHERE StudentId=@student AND EndAt IS NULL)
    THROW 51003,N'Aday artık uygun değil.',1;
  IF NOT EXISTS(SELECT 1 FROM yys.vBeds WHERE BedId=@BedId AND BlockId=@block AND [State]=N'Boş')
    THROW 51005,N'Yatak artık uygun değil.',1;
  SET @now=yys.LocalNow();
  INSERT yys.Stay(StudentId,StartAt) VALUES(@student,@now);
  SET @stay=SCOPE_IDENTITY();
  INSERT yys.Placement(StayId,BedId,StartAt) VALUES(@stay,@BedId,@now);
  IF NOT EXISTS(SELECT 1 FROM yys.Admission WHERE Id=@Id AND StayId=@stay AND ClosedBy=@actor)
    THROW 51003,N'Kabul tamamlanamadı.',1;
  INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action]) VALUES(@actor,N'Admission',@Id,N'Kabul');
  INSERT yys.Notification(AccountId,StudentId,Topic,Message,CreatedAt)
  SELECT Id,StudentId,N'Konaklama',N'Yatak atamanız tamamlandı.',@now FROM yys.vActiveIdentity WHERE StudentId=@student;
  EXEC yys.usp_AdmissionCharge @stay;
  COMMIT;
  SELECT @Id AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
