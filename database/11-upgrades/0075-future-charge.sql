-- Açık konaklamada ileri döneme izin verilir. Ayrılış, önceden düzenlenen borcu silmez.
CREATE OR ALTER PROCEDURE yys.usp_Charge
 @StayId int, @FeeTypeId int, @Period date, @DueDate date, @Amount decimal(12,2)
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@Result int;
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  IF NOT EXISTS(SELECT 1 FROM yys.Stay WHERE Id=@StayId AND EOMONTH(@Period)>=CONVERT(date,StartAt) AND (EndAt IS NULL OR @Period<=CONVERT(date,EndAt))) THROW 51004,N'Dönem konaklama dışında.',1;
  IF EXISTS(SELECT 1 FROM yys.Charge WHERE StayId=@StayId AND FeeTypeId=@FeeTypeId AND [Period]=@Period) THROW 51002,N'Dönem zaten borçlandırıldı.',1;
  INSERT yys.Charge(StayId,FeeTypeId,[Period],DueDate,Amount) VALUES(@StayId,@FeeTypeId,@Period,@DueDate,@Amount);
  SET @Result=SCOPE_IDENTITY();
  COMMIT;
  SELECT @Result AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
CREATE OR ALTER TRIGGER yys.tr_Charge
ON yys.[Charge]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;
    IF EXISTS (SELECT 1 FROM deleted)
        THROW 51009, N'Tahakkuk değiştirilemez veya silinemez.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.Stay s WITH (UPDLOCK,HOLDLOCK) ON s.Id=i.StayId
        WHERE EOMONTH(i.[Period])<CONVERT(date,s.StartAt)
           OR i.[Period]>EOMONTH(s.EndAt)
    ) THROW 51004, N'Ücret dönemi konaklama ayları içinde olmalıdır.', 1;

    INSERT yys.AuditEvent (AccountId, Entity, RecordId, [Action])
    SELECT TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')), N'Charge', i.Id, N'INSERT'
    FROM inserted i;
END;
GO
CREATE OR ALTER TRIGGER yys.tr_Stay
ON yys.[Stay]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;
    IF EXISTS (SELECT 1 FROM deleted d LEFT JOIN inserted i ON i.Id=d.Id WHERE i.Id IS NULL)
        THROW 51009, N'Konaklama silinemez.', 1;

    DECLARE @now datetime2(3)=yys.LocalNow();
    IF EXISTS (
        SELECT 1 FROM inserted i LEFT JOIN deleted d ON d.Id=i.Id
        WHERE i.StartAt>@now OR i.EndAt>@now
           OR i.StudentId<>d.StudentId OR i.StartAt<>d.StartAt
           OR (d.EndAt IS NOT NULL AND (i.EndAt IS NULL OR i.EndAt<>d.EndAt))
    ) THROW 51004, N'Konaklama geleceğe yazılamaz veya geriye dönük değiştirilemez.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.Stay x WITH (UPDLOCK,HOLDLOCK) ON x.StudentId=i.StudentId AND x.Id<>i.Id
        WHERE (i.EndAt IS NULL OR x.StartAt<i.EndAt) AND (x.EndAt IS NULL OR i.StartAt<x.EndAt)
    ) THROW 51007, N'Öğrencinin bu aralıkta başka bir konaklaması var.', 1;

    -- Ayrılma önce yerleştirmeyi, ardından konaklamayı kapatır.
    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.Placement p WITH (UPDLOCK,HOLDLOCK) ON p.StayId=i.Id
        WHERE i.EndAt IS NOT NULL AND (p.EndAt IS NULL OR p.EndAt>i.EndAt)
    ) THROW 51002, N'Konaklama kapanmadan önce yatak ataması sonlandırılmalıdır.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.GateEvent g WITH (UPDLOCK,HOLDLOCK) ON g.StayId=i.Id
        WHERE g.EventAt>=i.EndAt
    ) THROW 51013, N'Ayrılma son kapı hareketinden sonra olmalıdır.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.Charge c WITH (UPDLOCK,HOLDLOCK) ON c.StayId=i.Id
        WHERE c.IssuedAt>i.EndAt
    ) THROW 51004, N'Ayrılma zamanı son tahakkuk işleminden önce olamaz.', 1;

    -- Durum değişikliğinin izini yalnız izin tetikleyicisi yazar.
    UPDATE l
    SET [Status]=N'İptal'
    FROM yys.LeaveRequest l
    JOIN inserted i ON i.Id=l.StayId
    JOIN deleted d ON d.Id=i.Id
    WHERE d.EndAt IS NULL AND i.EndAt IS NOT NULL
      AND (l.[Status] IN (N'Taslak',N'Bekliyor')
           OR (l.[Status]=N'Onaylandı' AND l.EndAt>i.EndAt));

    INSERT yys.AuditEvent (AccountId, Entity, RecordId, [Action])
    SELECT TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')), N'Stay', i.Id,
           CASE WHEN d.Id IS NULL THEN N'INSERT' ELSE N'UPDATE' END
    FROM inserted i LEFT JOIN deleted d ON d.Id=i.Id
    WHERE d.Id IS NULL OR EXISTS (SELECT i.EndAt
                  EXCEPT SELECT d.EndAt);
END;
GO
