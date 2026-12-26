ALTER TABLE yys.Student ADD ArchivedAt datetime2(3) NULL;
GO
CREATE OR ALTER PROCEDURE yys.usp_StudentRecord @Id int,@Version binary(8),@Archive bit
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @actor int,@current binary(8),@archived datetime2(3);
  EXEC yys.usp_EditActor N'Student',@actor OUTPUT;
  SELECT @current=[Version],@archived=ArchivedAt FROM yys.Student WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id;
  IF @current IS NULL THROW 51001,N'Öğrenci bulunamadı.',1;
  IF @Version IS NULL OR @Version<>@current THROW 51003,N'Öğrenci değişti.',1;
  IF @Archive IS NULL OR @archived IS NOT NULL THROW 51009,N'İşlem geçersiz.',1;
  IF EXISTS(SELECT 1 FROM yys.Stay WHERE StudentId=@Id AND EndAt IS NULL)
   OR EXISTS(SELECT 1 FROM yys.Admission WHERE StudentId=@Id AND ClosedAt IS NULL)
   OR EXISTS(SELECT 1 FROM yys.ProgramApplication WHERE StudentId=@Id AND Status=N'Bekliyor')
   THROW 51035,N'Açık işlem var.',1;
  IF @Archive=1
  BEGIN
   UPDATE yys.Account SET Enabled=0 WHERE StudentId=@Id AND Enabled=1;
   UPDATE yys.Student SET ArchivedAt=yys.LocalNow() WHERE Id=@Id;
  END
  ELSE
  BEGIN
   IF EXISTS(SELECT 1 FROM yys.Stay WHERE StudentId=@Id)
    OR EXISTS(SELECT 1 FROM yys.Admission WHERE StudentId=@Id)
    OR EXISTS(SELECT 1 FROM yys.ProgramApplication WHERE StudentId=@Id)
    OR EXISTS(SELECT 1 FROM yys.Account WHERE StudentId=@Id)
    OR EXISTS(SELECT 1 FROM yys.Notification WHERE StudentId=@Id)
    THROW 51036,N'Öğrenci geçmişi korunmalıdır.',1;
   DELETE yys.Student WHERE Id=@Id;
  END;
  INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
  VALUES(@actor,N'Student',@Id,IIF(@Archive=1,N'ARCHIVE',N'DELETE'));
  COMMIT;
  SELECT @Id Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
CREATE OR ALTER TRIGGER yys.tr_StudentArchive ON yys.Student AFTER UPDATE,DELETE AS
BEGIN
 SET NOCOUNT ON;
 IF EXISTS(SELECT 1 FROM deleted WHERE ArchivedAt IS NOT NULL)
  THROW 51037,N'Arşiv kaydı değiştirilemez.',1;
END;
GO
CREATE OR ALTER TRIGGER yys.tr_StayArchive ON yys.Stay AFTER INSERT,UPDATE AS
BEGIN
 SET NOCOUNT ON;
 IF EXISTS(SELECT 1 FROM inserted i JOIN yys.Student s WITH(UPDLOCK,HOLDLOCK) ON s.Id=i.StudentId
  WHERE s.ArchivedAt IS NOT NULL)
  THROW 51037,N'Arşivdeki öğrenci için işlem yapılamaz.',1;
END;
GO
CREATE OR ALTER TRIGGER yys.tr_AdmissionArchive ON yys.Admission AFTER INSERT,UPDATE AS
BEGIN
 SET NOCOUNT ON;
 IF EXISTS(SELECT 1 FROM inserted i JOIN yys.Student s WITH(UPDLOCK,HOLDLOCK) ON s.Id=i.StudentId
  WHERE s.ArchivedAt IS NOT NULL)
  THROW 51037,N'Arşivdeki öğrenci için işlem yapılamaz.',1;
END;
GO
CREATE OR ALTER TRIGGER yys.tr_AccountArchive ON yys.Account AFTER INSERT,UPDATE AS
BEGIN
 SET NOCOUNT ON;
 IF EXISTS(SELECT 1 FROM inserted i JOIN yys.Student s WITH(UPDLOCK,HOLDLOCK) ON s.Id=i.StudentId
  WHERE s.ArchivedAt IS NOT NULL AND i.Enabled=1)
  THROW 51037,N'Arşivdeki öğrenci için işlem yapılamaz.',1;
END;
GO
CREATE OR ALTER TRIGGER yys.tr_ProgramApplicationArchive ON yys.ProgramApplication AFTER INSERT,UPDATE AS
BEGIN
 SET NOCOUNT ON;
 IF EXISTS(SELECT 1 FROM inserted i JOIN yys.Student s WITH(UPDLOCK,HOLDLOCK) ON s.Id=i.StudentId
  WHERE s.ArchivedAt IS NOT NULL)
  THROW 51037,N'Arşivdeki öğrenci için işlem yapılamaz.',1;
END;
GO
