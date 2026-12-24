-- Yönetim yeni kimliği ve kabul yetkisini tek işlemde oluşturabilir.
CREATE OR ALTER PROCEDURE yys.usp_AssignAdmission
 @BlockId int, @Id int=NULL,@Version binary(8)=NULL,@Number nvarchar(20)=NULL,
 @FirstName nvarchar(60)=NULL,@LastName nvarchar(60)=NULL,@BirthDate date=NULL,@Phone nvarchar(24)=NULL
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@actor int,@now datetime2(3);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  EXEC yys.usp_RequireWrite N'Yönetim',@actor OUTPUT;
  SET @now=yys.LocalNow();
  IF NOT EXISTS(SELECT 1 FROM yys.[Block] WHERE Id=@BlockId) THROW 51004,N'Bina seçin.',1;
  IF @Id IS NULL
  BEGIN
   IF @Version IS NOT NULL OR @BirthDate>=CONVERT(date,@now) THROW 51004,N'Kimlik bilgileri geçersiz.',1;
   INSERT yys.Student([Number],FirstName,LastName,BirthDate,Phone) VALUES(@Number,@FirstName,@LastName,@BirthDate,@Phone);
   SET @Id=SCOPE_IDENTITY();
   INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action]) VALUES(@actor,N'Student',@Id,N'INSERT');
  END
  ELSE IF NOT EXISTS(SELECT 1 FROM yys.Student WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id AND [Version]=@Version)
    THROW 51003,N'Öğrenci kaydı değişti.',1;
  IF EXISTS(SELECT 1 FROM yys.Stay WHERE StudentId=@Id AND EndAt IS NULL)
    THROW 51002,N'Öğrenci kabul için uygun değil.',1;
  IF NOT EXISTS(SELECT 1 FROM yys.Admission WHERE StudentId=@Id AND BlockId=@BlockId AND ClosedAt IS NULL)
  BEGIN
   UPDATE yys.Admission SET ClosedBy=@actor,ClosedAt=@now WHERE StudentId=@Id AND ClosedAt IS NULL;
   INSERT yys.Admission(StudentId,BlockId,AssignedBy,AssignedAt) VALUES(@Id,@BlockId,@actor,@now);
   INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action]) VALUES(@actor,N'Admission',SCOPE_IDENTITY(),N'Atama');
   INSERT yys.Notification(AccountId,StaffId,BlockId,Topic,Message,CreatedAt)
   SELECT Id,StaffId,BlockId,N'Kabul',N'Yeni bir öğrenci kabul için binanıza yönlendirildi.',@now
   FROM yys.vActiveIdentity WHERE BlockId=@BlockId;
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
-- Yönetim doğrudan yatak atadığında eski kabul yetkisi de kapanır.
CREATE OR ALTER TRIGGER yys.tr_AdmissionPlacement ON yys.Placement AFTER INSERT AS
BEGIN
 SET NOCOUNT ON;
 UPDATE a SET ClosedAt=yys.LocalNow(),ClosedBy=TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')),
              StayId=CASE WHEN a.BlockId=r.BlockId THEN i.StayId END
 FROM yys.Admission a JOIN yys.Stay s ON s.StudentId=a.StudentId
 JOIN inserted i ON i.StayId=s.Id JOIN yys.Bed b ON b.Id=i.BedId JOIN yys.Room r ON r.Id=b.RoomId
 WHERE a.ClosedAt IS NULL AND s.EndAt IS NULL AND i.EndAt IS NULL;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Admissions @Page int
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @block int=(SELECT BlockId FROM yys.ActiveSession() WHERE [Role]=N'Bina Müdürü');
 IF @block IS NULL THROW 51015,N'Bina müdürü yetkisi gerekli.',1;
 SELECT a.Id,a.[Version],s.[Number],CONCAT(s.FirstName,N' ',s.LastName) AS [Name],COUNT(*) OVER() AS Total
 FROM yys.Admission a JOIN yys.Student s ON s.Id=a.StudentId
 WHERE a.BlockId=@block AND a.ClosedAt IS NULL
 AND NOT EXISTS(SELECT 1 FROM yys.Stay WHERE StudentId=s.Id AND EndAt IS NULL)
 ORDER BY a.Id DESC OFFSET (CONVERT(bigint,@Page)-1)*20 ROWS FETCH NEXT 20 ROWS ONLY;
 SELECT BedId,Label FROM yys.vBeds WHERE BlockId=@block AND [State]=N'Boş' ORDER BY Label,BedId;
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
  COMMIT;
  SELECT @Id AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
