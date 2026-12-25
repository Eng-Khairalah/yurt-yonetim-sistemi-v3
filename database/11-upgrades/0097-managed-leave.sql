CREATE OR ALTER TRIGGER yys.tr_LeaveRequest
ON yys.[LeaveRequest]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    IF EXISTS (
        SELECT 1 FROM deleted d LEFT JOIN inserted i ON i.Id=d.Id
        WHERE i.Id IS NULL AND d.[Status]<>N'Taslak'
    ) THROW 51009, N'Yalnızca izin taslağı silinebilir.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.Stay s WITH (UPDLOCK,HOLDLOCK) ON s.Id=i.StayId
        LEFT JOIN deleted d ON d.Id=i.Id
        WHERE i.StartAt<s.StartAt
           OR i.[Status] COLLATE Latin1_General_100_BIN2 NOT IN
              (N'Taslak',N'Bekliyor',N'Onaylandı',N'Reddedildi',N'İptal')
           OR DATALENGTH(i.[Status])<>DATALENGTH(RTRIM(i.[Status]))
           OR (s.EndAt IS NOT NULL AND (i.[Status]<>N'İptal'
               OR (d.[Status]=N'Onaylandı' AND d.EndAt<=s.EndAt)))
           OR (d.Id IS NULL AND i.[Status]<>N'Taslak')
           OR i.StayId<>d.StayId OR ((i.Status<>N'Taslak' OR d.Status<>N'Taslak') AND (i.StartAt<>d.StartAt OR i.EndAt<>d.EndAt
           OR CONVERT(varbinary(480),i.Reason)<>CONVERT(varbinary(480),d.Reason)))
           OR (i.[Status]<>d.[Status] AND NOT (
                (d.[Status]=N'Taslak' AND i.[Status] IN (N'Bekliyor',N'İptal'))
             OR (d.[Status]=N'Bekliyor' AND i.[Status] IN (N'Onaylandı',N'Reddedildi',N'İptal'))
             OR (d.[Status]=N'Onaylandı' AND i.[Status]=N'İptal')
           ))
    ) THROW 51009, N'Konaklama veya izin durumu bu işleme uygun değil.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.LeaveRequest x WITH (UPDLOCK,HOLDLOCK) ON x.StayId=i.StayId AND x.Id<>i.Id
        WHERE i.[Status]=N'Onaylandı' AND x.[Status]=N'Onaylandı'
          AND i.StartAt<x.EndAt AND x.StartAt<i.EndAt
    ) THROW 51007, N'Bu tarihlerde onaylanmış bir izin var.', 1;

    INSERT yys.AuditEvent (AccountId, Entity, RecordId, [Action])
    SELECT TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')), N'LeaveRequest', COALESCE(i.Id,d.Id),
           CASE WHEN i.Id IS NULL THEN N'DELETE' WHEN d.Id IS NULL THEN N'INSERT'
                ELSE CONCAT(d.[Status],N' → ',i.[Status]) END
    FROM inserted i FULL OUTER JOIN deleted d ON d.Id=i.Id
    WHERE i.Id IS NULL OR d.Id IS NULL OR i.[Status]<>d.[Status];
END;
GO
-- Eski izinlere dokunulmaz. Yeni taslak, gönderim ve onay güncel kurala tabidir.
CREATE OR ALTER TRIGGER yys.tr_LeavePolicy ON yys.LeaveRequest AFTER INSERT, UPDATE
AS
BEGIN
 SET NOCOUNT ON;
 SELECT i.Id,i.StayId,i.StartAt,i.EndAt INTO #CheckLeave
 FROM inserted i LEFT JOIN deleted d ON d.Id=i.Id
 WHERE (i.Status=N'Taslak' AND (d.Id IS NULL OR d.Status=N'Taslak'))
    OR (d.Status=N'Taslak' AND i.Status=N'Bekliyor')
    OR (d.Status=N'Bekliyor' AND i.Status=N'Onaylandı');
 IF @@ROWCOUNT=0 RETURN;
 DECLARE @days int=(SELECT MaxLeaveDays FROM yys.ResidencePolicy WITH(HOLDLOCK) WHERE Id=1);
 IF @days IS NULL OR EXISTS(SELECT 1 FROM #CheckLeave WHERE DATEDIFF_BIG(millisecond,StartAt,EndAt)>CONVERT(bigint,@days)*86400000)
    THROW 51027,N'İzin süresi yurt sınırını aşıyor.',1;
 IF EXISTS(SELECT 1 FROM #CheckLeave i JOIN yys.LeaveRequest x WITH(UPDLOCK,HOLDLOCK)
    ON x.StayId=i.StayId AND x.Id<>i.Id AND x.Status IN(N'Taslak',N'Bekliyor',N'Onaylandı')
    WHERE i.StartAt<x.EndAt AND x.StartAt<i.EndAt)
    THROW 51028,N'Tarihler başka bir izinle çakışıyor.',1;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_ResidentDrafts @PlacementId int
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @actor int,@stay int;
 SELECT @actor=a.Id,@stay=b.StayId FROM yys.ActiveSession() a
 JOIN yys.vBeds b ON b.BlockId=a.BlockId AND b.PlacementId=@PlacementId WHERE a.[Role]=N'Bina Müdürü';
 IF @stay IS NULL THROW 51015,N'Yerleşim yetkisi gerekli.',1;
 SELECT l.Id,l.StartAt,l.EndAt,l.Reason,l.[Version] FROM yys.LeaveRequest l
 WHERE l.StayId=@stay AND l.Status=N'Taslak' AND EXISTS(
 SELECT 1 FROM yys.LeaveStatusHistory h WHERE h.LeaveRequestId=l.Id AND h.AccountId=@actor AND h.Status=N'Taslak')
 ORDER BY l.StartAt,l.Id;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_ManagedLeave
 @Action nvarchar(16),@PlacementId int=NULL,@StayId int=NULL,@Id int=NULL,@Version binary(8)=NULL,
 @StartAt datetime2(3)=NULL,@EndAt datetime2(3)=NULL,@Reason nvarchar(240)=NULL
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@actor int,@block int,@current binary(8),@role nvarchar(16);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SELECT @role=[Role] FROM yys.ActiveSession();
  IF @PlacementId IS NOT NULL
  BEGIN
   IF @StayId IS NOT NULL THROW 51004,N'Tek yerleşim seçin.',1;
   SELECT @StayId=StayId,@block=BlockId FROM yys.vBeds WHERE PlacementId=@PlacementId;
  END
  ELSE IF @role=N'Yönetici'
   SELECT @block=BlockId FROM yys.vBeds WHERE StayId=@StayId;
  IF @block IS NULL THROW 51015,N'Etkin yerleşim gerekli.',1;
  EXEC yys.usp_RequireWrite N'Kayıt',@actor OUTPUT,@TargetBlockId=@block;
  IF @Action IS NULL OR @Action NOT IN(N'Taslak',N'Gönder',N'İptal') THROW 51004,N'İşlem geçersiz.',1;
  IF @Id IS NOT NULL
  BEGIN
   SELECT @current=[Version] FROM yys.LeaveRequest WITH(UPDLOCK,HOLDLOCK)
   WHERE Id=@Id AND StayId=@StayId AND Status=N'Taslak';
   IF @current IS NULL OR @Version IS NULL OR @current<>@Version THROW 51003,N'Taslak değişti.',1;
   IF @role<>N'Yönetici' AND NOT EXISTS(SELECT 1 FROM yys.LeaveStatusHistory
     WHERE LeaveRequestId=@Id AND AccountId=@actor AND Status=N'Taslak')
    THROW 51015,N'Taslak yetkisi gerekli.',1;
  END;
  IF @Action=N'İptal'
  BEGIN
   IF @Id IS NULL THROW 51004,N'Taslak seçin.',1;
   UPDATE yys.LeaveRequest SET Status=N'İptal' WHERE Id=@Id;
  END
  ELSE
  BEGIN
   IF @StartAt IS NULL OR @EndAt IS NULL OR @StartAt<yys.LocalNow() OR @EndAt<=@StartAt
     OR NULLIF(TRIM(@Reason),N'') IS NULL THROW 51004,N'Tarih ve gerekçeyi kontrol edin.',1;
   IF @Id IS NULL
   BEGIN
    IF @Version IS NOT NULL THROW 51004,N'Yeni taslağa sürüm verilemez.',1;
    INSERT yys.LeaveRequest(StayId,StartAt,EndAt,Reason) VALUES(@StayId,@StartAt,@EndAt,@Reason);
    SET @Id=SCOPE_IDENTITY();
   END
   ELSE
   BEGIN
    UPDATE yys.LeaveRequest SET StartAt=@StartAt,EndAt=@EndAt,Reason=@Reason WHERE Id=@Id;
    INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action]) VALUES(@actor,N'LeaveRequest',@Id,N'Taslak düzenleme');
   END;
   IF @Action=N'Gönder' UPDATE yys.LeaveRequest SET Status=N'Bekliyor' WHERE Id=@Id;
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
