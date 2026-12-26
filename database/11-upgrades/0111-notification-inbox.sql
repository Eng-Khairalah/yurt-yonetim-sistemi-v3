CREATE OR ALTER TRIGGER yys.tr_ProgramApplication ON yys.ProgramApplication AFTER INSERT,UPDATE AS
BEGIN
 SET NOCOUNT ON;
 INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
 SELECT COALESCE(ChangedBy,AccountId),N'ProgramApplication',Id,[Status] FROM inserted;
 INSERT yys.Notification(AccountId,StudentId,Topic,Message,CreatedAt)
 SELECT a.Id,a.StudentId,CONCAT(N'Katılım/',i.ProgramId),CONCAT(N'Program #',i.ProgramId,N' · ',i.[Status]),yys.LocalNow()
 FROM inserted i JOIN yys.vActiveIdentity a ON a.StudentId=i.StudentId;
 INSERT yys.Notification(AccountId,StaffId,Topic,Message,CreatedAt)
 SELECT a.Id,a.StaffId,CONCAT(N'Başvuru/',i.ProgramId,N'/',i.Id),
 CONCAT(LEFT(CONCAT(s.FirstName,N' ',s.LastName),55),N', ',LEFT(p.Name,75),N' programına başvurdu.'),yys.LocalNow()
 FROM inserted i JOIN yys.Student s ON s.Id=i.StudentId JOIN yys.Program p ON p.Id=i.ProgramId
 CROSS JOIN yys.vActiveIdentity a
 WHERE a.[Role]=N'Yönetici' AND i.Status=N'Bekliyor' AND NOT EXISTS(SELECT 1 FROM deleted d WHERE d.Id=i.Id);
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Notifications @Page int,@UnreadOnly bit=0
AS
BEGIN
 SET NOCOUNT ON;
 SELECT *,COUNT(*) OVER() AS Total,COUNT(CASE WHEN ReadAt IS NULL THEN 1 END) OVER() AS Unread
 FROM yys.MyNotifications() WHERE @UnreadOnly=0 OR ReadAt IS NULL ORDER BY Id DESC
 OFFSET (CONVERT(bigint,@Page)-1)*15 ROWS FETCH NEXT 15 ROWS ONLY;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_ReadNotification @Id int,@All bit=0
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
  IF @All=0 AND NOT EXISTS(SELECT 1 FROM yys.MyNotifications() WHERE Id=@Id)
     THROW 51015,N'Bildirim erişilebilir değil.',1;
  UPDATE n SET ReadAt=yys.LocalNow() FROM yys.Notification n JOIN yys.MyNotifications() m ON n.Id=m.Id
  WHERE (@All=1 OR n.Id=@Id) AND n.ReadAt IS NULL;
  COMMIT;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
