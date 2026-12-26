CREATE OR ALTER TRIGGER yys.tr_Room
ON yys.[Room]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;
    IF EXISTS (SELECT 1 FROM deleted d LEFT JOIN inserted i ON i.Id=d.Id WHERE i.Id IS NULL)
        BEGIN
        DECLARE @actor int;
        EXEC yys.usp_RequireWrite N'Yönetim',@actor OUTPUT;
        INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
        SELECT @actor,N'Room',d.Id,N'DELETE' FROM deleted d
        WHERE NOT EXISTS(SELECT 1 FROM inserted i WHERE i.Id=d.Id);
    END;

    IF EXISTS (
        SELECT 1 FROM inserted i JOIN deleted d ON d.Id=i.Id
        JOIN yys.Bed b WITH (UPDLOCK,HOLDLOCK) ON b.RoomId=i.Id
        JOIN yys.Placement p WITH (UPDLOCK,HOLDLOCK) ON p.BedId=b.Id
        WHERE (i.Enabled=0 AND p.EndAt IS NULL) OR i.BlockId<>d.BlockId
    ) THROW 51002, N'Oda doluyken kapatılamaz, atama geçmişi varsa taşınamaz.', 1;

    INSERT yys.AuditEvent (AccountId, Entity, RecordId, [Action])
    SELECT TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')), N'Room', i.Id,
           CASE WHEN d.Id IS NULL THEN N'INSERT' ELSE N'UPDATE' END
    FROM inserted i LEFT JOIN deleted d ON d.Id=i.Id
    WHERE d.Id IS NULL OR EXISTS (SELECT i.BlockId, CONVERT(varbinary(24),i.[Number]), i.Enabled
                  EXCEPT SELECT d.BlockId, CONVERT(varbinary(24),d.[Number]), d.Enabled);
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_RemoveLocation @Kind nvarchar(12),@Id int,@Version binary(8)
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @actor int,@current binary(8);
  IF @Kind IS NULL OR @Kind NOT IN(N'Room',N'Block') THROW 51004,N'Kayıt türü geçersiz.',1;
  EXEC yys.usp_EditActor @Kind,@actor OUTPUT;
  IF @Kind=N'Room'
   SELECT @current=[Version] FROM yys.Room WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id;
  ELSE
   SELECT @current=[Version] FROM yys.Block WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id;
  IF @current IS NULL THROW 51001,N'Kayıt bulunamadı.',1;
  IF @Version IS NULL OR @Version<>@current THROW 51003,N'Kayıt değişti.',1;
  IF @Kind=N'Room'
  BEGIN
   IF EXISTS(SELECT 1 FROM yys.Bed b JOIN yys.Placement p ON p.BedId=b.Id WHERE b.RoomId=@Id)
    THROW 51030,N'Yerleşim geçmişi var.',1;
   IF EXISTS(SELECT 1 FROM yys.Bed WHERE RoomId=@Id)
    THROW 51031,N'Yatak kaydı var.',1;
   DELETE yys.Room WHERE Id=@Id;
  END
  ELSE
  BEGIN
   IF EXISTS(SELECT 1 FROM yys.Room WHERE BlockId=@Id) THROW 51032,N'Oda kaydı var.',1;
   IF EXISTS(SELECT 1 FROM yys.Account WHERE BlockId=@Id)
    OR EXISTS(SELECT 1 FROM yys.AccountAssignmentHistory WHERE BlockId=@Id)
    OR EXISTS(SELECT 1 FROM yys.StaffDuty WHERE BlockId=@Id)
    THROW 51033,N'Hesap veya görev geçmişi var.',1;
   IF EXISTS(SELECT 1 FROM yys.Admission WHERE BlockId=@Id)
    OR EXISTS(SELECT 1 FROM yys.Notification WHERE BlockId=@Id)
    OR EXISTS(SELECT 1 FROM yys.ProgramAudience WHERE BlockId=@Id)
    OR EXISTS(SELECT 1 FROM yys.ServiceTicket WHERE SharedBlockId=@Id)
    THROW 51034,N'Bina geçmişi var.',1;
   DELETE yys.Block WHERE Id=@Id;
   INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action]) VALUES(@actor,N'Block',@Id,N'DELETE');
  END;
  COMMIT;
  SELECT @Id Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
