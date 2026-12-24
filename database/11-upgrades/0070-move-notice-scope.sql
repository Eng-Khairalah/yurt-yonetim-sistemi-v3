CREATE OR ALTER TRIGGER yys.tr_MoveNotice ON yys.MoveRequest AFTER INSERT,UPDATE AS
BEGIN
 SET NOCOUNT ON;
 IF NOT EXISTS(SELECT 1 FROM inserted) RETURN;
 INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
 SELECT COALESCE(i.ClosedBy,i.AccountId),N'MoveRequest',i.Id,i.[Status] FROM inserted i;
 INSERT yys.Notification(AccountId,StudentId,StaffId,BlockId,Topic,Message,CreatedAt)
 SELECT a.Id,a.StudentId,a.StaffId,a.BlockId,N'Taşıma',CONCAT(N'Yatak değişikliği #',i.Id,N' · ',i.[Status]),yys.LocalNow()
 FROM inserted i JOIN yys.Placement p ON p.Id=i.PlacementId JOIN yys.Stay s ON s.Id=p.StayId
 JOIN yys.Bed originBed ON originBed.Id=p.BedId JOIN yys.Room src ON src.Id=originBed.RoomId
 JOIN yys.Bed targetBed ON targetBed.Id=i.BedId JOIN yys.Room dst ON dst.Id=targetBed.RoomId
 JOIN yys.vActiveIdentity a ON a.StudentId=s.StudentId OR (i.ClosedAt IS NULL AND
   (a.[Role]=N'Yönetici' OR (a.CanDecideMove=1 AND a.BlockId=src.BlockId AND a.BlockId=dst.BlockId)));
END;
GO
