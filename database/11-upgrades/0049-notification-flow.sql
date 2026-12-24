-- Gerekçe, ad, borç ve yatak bilgileri bildirim metnine girmez.
CREATE OR ALTER TRIGGER yys.tr_NotifyLeave ON yys.LeaveRequest AFTER INSERT,UPDATE AS
BEGIN
 SET NOCOUNT ON;
 INSERT yys.Notification(AccountId,StudentId,StaffId,BlockId,Topic,Message,CreatedAt)
 SELECT a.Id,a.StudentId,a.StaffId,a.BlockId,N'İzin',
   CONCAT(N'İzin talebi #',i.Id,N' · ',i.[Status]),yys.LocalNow()
 FROM inserted i LEFT JOIN deleted d ON i.Id=d.Id
 JOIN yys.Stay s ON s.Id=i.StayId
 JOIN yys.vActiveIdentity a ON a.StudentId=s.StudentId OR
    (i.[Status]=N'Bekliyor' AND (a.[Role]=N'Yönetici' OR
       (a.CanDecideLeave=1 AND EXISTS(SELECT 1 FROM yys.vBeds b WHERE b.StayId=s.Id AND b.BlockId=a.BlockId))))
 WHERE i.[Status]<>N'Taslak' AND (d.Id IS NULL OR d.[Status]<>i.[Status]);
END;
GO
CREATE OR ALTER TRIGGER yys.tr_NotifyCheckout ON yys.Stay AFTER UPDATE AS
BEGIN
 SET NOCOUNT ON;
 INSERT yys.Notification(AccountId,StudentId,Topic,Message,CreatedAt)
 SELECT a.Id,a.StudentId,N'Konaklama',N'Yurttan ayrılış işleminiz tamamlandı.',yys.LocalNow()
 FROM inserted i JOIN deleted d ON i.Id=d.Id
 JOIN yys.vActiveIdentity a ON a.StudentId=i.StudentId
 WHERE d.EndAt IS NULL AND i.EndAt IS NOT NULL;
END;
GO
CREATE OR ALTER TRIGGER yys.tr_NotifyDeparture ON yys.DepartureRequest AFTER INSERT AS
BEGIN
 SET NOCOUNT ON;
 INSERT yys.Notification(AccountId,StaffId,Topic,Message,CreatedAt)
 SELECT a.Id,a.StaffId,N'Ayrılış',CONCAT(N'Ayrılış talebi #',i.Id,N' değerlendirmenizi bekliyor.'),yys.LocalNow()
 FROM inserted i CROSS JOIN yys.vActiveIdentity a
 WHERE i.Escalated=1 AND a.[Role]=N'Yönetici';
END;
GO
CREATE OR ALTER FUNCTION yys.MyNotifications()
RETURNS TABLE AS RETURN (
 SELECT n.Id,n.Topic,n.Message,n.CreatedAt,n.ReadAt
 FROM yys.Notification n JOIN yys.ActiveSession() a ON a.Id=n.AccountId
 WHERE (n.StudentId=a.StudentId OR n.StaffId=a.StaffId)
   AND (n.BlockId=a.BlockId OR (n.BlockId IS NULL AND a.BlockId IS NULL))
   AND (a.BlockId IS NULL OR n.Topic<>N'İzin' OR a.CanDecideLeave=1)
);
GO
DENY SELECT ON OBJECT::yys.MyNotifications TO YysApp;
GO
CREATE OR ALTER PROCEDURE yys.usp_Notifications @Page int
AS
BEGIN
 SET NOCOUNT ON;
 SELECT *,COUNT(*) OVER() AS Total,COUNT(CASE WHEN ReadAt IS NULL THEN 1 END) OVER() AS Unread
 FROM yys.MyNotifications() ORDER BY Id DESC
 OFFSET (CONVERT(bigint,@Page)-1)*15 ROWS FETCH NEXT 15 ROWS ONLY;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_ReadNotification @Id int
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
  IF NOT EXISTS(SELECT 1 FROM yys.MyNotifications() WHERE Id=@Id)
     THROW 51015,N'Bildirim erişilebilir değil.',1;
  UPDATE yys.Notification SET ReadAt=yys.LocalNow() WHERE Id=@Id AND ReadAt IS NULL;
  COMMIT;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
