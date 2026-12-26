ALTER TABLE yys.Admission ADD RejectionReason nvarchar(300) NULL;
GO
ALTER TABLE yys.Admission WITH CHECK ADD CONSTRAINT CK_Admission_Reason CHECK (
 RejectionReason IS NULL OR (ClosedAt IS NOT NULL AND StayId IS NULL AND LEN(TRIM(RejectionReason))>0));
GO
CREATE OR ALTER PROCEDURE yys.usp_RejectAdmission @Id int,@Version binary(8),@Reason nvarchar(300)
AS
BEGIN
 SET NOCOUNT ON;
 SET XACT_ABORT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@actor int,@block int,@now datetime2(3);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SELECT @block=BlockId FROM yys.ActiveSession() WHERE [Role]=N'Bina Müdürü';
  IF @block IS NULL THROW 51015,N'Bina müdürü yetkisi gerekli.',1;
  EXEC yys.usp_RequireWrite N'Kayıt',@actor OUTPUT,@TargetBlockId=@block;
  IF NULLIF(TRIM(@Reason),N'') IS NULL THROW 51004,N'Gerekçe gerekli.',1;
  SET @now=yys.LocalNow();
  UPDATE yys.Admission SET ClosedAt=@now,ClosedBy=@actor,RejectionReason=TRIM(@Reason)
   WHERE Id=@Id AND BlockId=@block AND ClosedAt IS NULL AND [Version]=@Version;
  IF @@ROWCOUNT<>1 THROW 51003,N'Kabul kaydı değişti.',1;
  INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action]) VALUES(@actor,N'Admission',@Id,N'Ret');
  INSERT yys.Notification(AccountId,StaffId,Topic,Message,CreatedAt)
   SELECT i.Id,i.StaffId,N'Kabul',CONCAT(N'Kabul talebi #',@Id,N' reddedildi. Öğrenci kaydını inceleyin.'),@now
   FROM yys.vActiveIdentity i WHERE i.[Role]=N'Yönetici';
  COMMIT;
  SELECT @Id AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_LocalStudent @AdmissionId int=NULL,@PlacementId int=NULL
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @block int=(SELECT BlockId FROM yys.ActiveSession() WHERE [Role]=N'Bina Müdürü');
 IF @block IS NULL THROW 51015,N'Bina yetkisi gerekli.',1;
 SELECT s.Number,CONCAT(s.FirstName,N' ',s.LastName) AS [Name],s.Phone,s.BirthDate,
 b.[Name] AS BlockName,x.Label,x.Since,x.[Status]
 FROM (
  SELECT a.StudentId,CONVERT(nvarchar(150),NULL) Label,a.AssignedAt Since,N'Kabul bekliyor' AS [Status]
  FROM yys.Admission a WHERE a.Id=@AdmissionId AND a.ClosedAt IS NULL AND a.BlockId=@block AND @PlacementId IS NULL
  UNION ALL
  SELECT v.StudentId,v.Label,p.StartAt,N'Konaklıyor' FROM yys.vBeds v JOIN yys.Placement p ON p.Id=v.PlacementId
  WHERE v.BlockId=@block AND v.PlacementId=@PlacementId AND @AdmissionId IS NULL
 ) x JOIN yys.Student s ON s.Id=x.StudentId JOIN yys.Block b ON b.Id=@block WHERE s.ArchivedAt IS NULL;
 IF @@ROWCOUNT=0 THROW 51015,N'Öğrenci kapsam dışında.',1;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_AdmissionHistory @Id int
AS
BEGIN
 SET NOCOUNT ON;
 IF NOT EXISTS(SELECT 1 FROM yys.ActiveSession() WHERE [Role]=N'Yönetici') THROW 51015,N'Yönetim yetkisi gerekli.',1;
 SELECT a.Id,b.[Name] AS BlockName,a.AssignedAt,a.ClosedAt,a.RejectionReason,a.StayId
 FROM yys.Admission a JOIN yys.Block b ON b.Id=a.BlockId WHERE a.StudentId=@Id ORDER BY a.Id DESC;
END;
GO
