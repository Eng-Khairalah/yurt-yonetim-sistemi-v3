CREATE OR ALTER PROCEDURE yys.usp_Moves @Page int,@Source int=NULL
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @student int,@block int,@actor int,@role nvarchar(16),@placement int;
 SELECT @actor=Id,@student=StudentId,@block=BlockId,@role=[Role] FROM yys.ActiveSession()
 WHERE [Role] IN(N'Yönetici',N'Öğrenci') OR ([Role]=N'Bina Müdürü' AND CanDecideMove=1);
 IF @actor IS NULL THROW 51015,N'Talep listesine erişilemiyor.',1;
 SELECT @placement=PlacementId FROM yys.vBeds WHERE StudentId=@student;
 IF @Source IS NOT NULL
 BEGIN
    IF @role=N'Öğrenci' OR NOT EXISTS(SELECT 1 FROM yys.vBeds WHERE PlacementId=@Source AND (BlockId=@block OR @role=N'Yönetici'))
        THROW 51015,N'Yerleştirme kapsam dışında.',1;
    SET @placement=@Source;
 END;
 SELECT @placement AS PlacementId,(SELECT BlockId FROM yys.vBeds WHERE PlacementId=@placement) AS BlockId,
 (SELECT CONCAT(s.FirstName,N' ',s.LastName) FROM yys.vBeds b JOIN yys.Student s ON s.Id=b.StudentId WHERE b.PlacementId=@placement) AS StudentName;
 SELECT m.Id,CONVERT(bit,IIF(a.BlockId<>b.BlockId,1,0)) AS InterBuilding,
        CONVERT(bit,IIF(@role=N'Yönetici' OR (@role=N'Bina Müdürü' AND a.BlockId=b.BlockId),1,0)) AS CanDecide,
        m.[Version],m.[Status],m.Reason,m.RequestedAt,m.ClosedAt,m.DecisionReason,
        a.Label AS SourceLabel,b.Label AS TargetLabel,CONCAT(s.FirstName,N' ',s.LastName) AS StudentName,
        CONVERT(bit,IIF(b.[State]=N'Boş',1,0)) AS Available,COUNT(*) OVER() AS Total
 FROM yys.MoveRequest m JOIN yys.Placement p ON p.Id=m.PlacementId
 JOIN yys.Stay t ON t.Id=p.StayId JOIN yys.Student s ON s.Id=t.StudentId
 JOIN yys.vBeds a ON a.BedId=p.BedId JOIN yys.vBeds b ON b.BedId=m.BedId
 WHERE t.StudentId=@student OR @role=N'Yönetici'
   OR (@role=N'Bina Müdürü' AND a.BlockId=@block)
 ORDER BY CASE WHEN m.ClosedAt IS NULL THEN 0 ELSE 1 END,m.Id DESC
 OFFSET (CONVERT(bigint,@Page)-1)*20 ROWS FETCH NEXT 20 ROWS ONLY;
 SELECT BedId,Label FROM yys.vBeds WHERE @placement IS NOT NULL AND [State]=N'Boş'
 ORDER BY Label,BedId;
 SELECT k.Id AS BlockId,k.Code AS BlockCode,k.[Name] AS BlockName,r.Id AS RoomId,r.[Number] AS RoomNumber,
   COUNT(CASE WHEN v.[State]<>N'Kaldırıldı' THEN 1 END) AS Capacity,
   COUNT(CASE WHEN v.[State]=N'Boş' THEN 1 END) AS Available,
   JSON_QUERY((SELECT b.BedId,b.BedCode FROM yys.vBeds b WHERE b.RoomId=r.Id AND b.[State]=N'Boş'
      ORDER BY b.BedCode,b.BedId FOR JSON PATH)) AS Choices
 FROM yys.Room r JOIN yys.Block k ON k.Id=r.BlockId LEFT JOIN yys.vBeds v ON v.RoomId=r.Id
 WHERE @placement IS NOT NULL AND r.Enabled=1
 GROUP BY k.Id,k.Code,k.[Name],r.Id,r.[Number]
 ORDER BY k.Code,r.[Number];
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Move
 @Action nvarchar(20),@Id int=NULL,@Version binary(8)=NULL,@PlacementId int=NULL,@BedId int=NULL,@Reason nvarchar(400)
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@actor int,@student int,@src int,@dst int,@stay int,@new int,@now datetime2(3),@current binary(8);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  IF @Action IS NULL OR NULLIF(LTRIM(RTRIM(@Reason)),N'') IS NULL THROW 51004,N'Gerekçe gerekli.',1;
  SET @now=yys.LocalNow();
  IF @Id IS NOT NULL
  BEGIN
   IF @PlacementId IS NOT NULL OR @BedId IS NOT NULL OR @Action NOT IN(N'Geri çekildi',N'Onaylandı',N'Reddedildi')
      THROW 51004,N'Geçersiz karar.',1;
   SELECT @PlacementId=PlacementId,@BedId=BedId,@current=[Version] FROM yys.MoveRequest WITH(UPDLOCK,HOLDLOCK)
   WHERE Id=@Id AND ClosedAt IS NULL;
  END;
  SELECT @student=StudentId,@src=BlockId,@stay=StayId FROM yys.vBeds WHERE PlacementId=@PlacementId;
  SELECT @dst=BlockId FROM yys.vBeds WHERE BedId=@BedId;
  IF @stay IS NULL OR @dst IS NULL THROW 51003,N'Güncel yerleştirme gerekli.',1;
  IF @Action=N'Gönder' AND EXISTS(SELECT 1 FROM yys.ActiveSession() WHERE [Role] IN(N'Yönetici',N'Bina Müdürü'))
  BEGIN
   -- Kaynak binanın müdürü merkez kararı için talep açabilir. Karar gerçek hedefle ayrıca doğrulanır.
   SELECT @actor=Id FROM yys.ActiveSession() WHERE [Role]=N'Yönetici'
    OR ([Role]=N'Bina Müdürü' AND CanDecideMove=1 AND BlockId=@src);
   IF @actor IS NULL THROW 51015,N'Kaynak bina yetkisi gerekli.',1;
  END
  ELSE IF @Action IN(N'Gönder',N'Geri çekildi')
   EXEC yys.usp_RequireWrite N'Öğrenci',@actor OUTPUT,@TargetStudentId=@student;
  ELSE EXEC yys.usp_RequireWrite N'Taşıma kararı',@actor OUTPUT,@TargetBlockId=@src,@DestinationBlockId=@dst;
  IF @Action IN(N'Gönder',N'Onaylandı') AND NOT EXISTS(SELECT 1 FROM yys.vBeds WHERE BedId=@BedId AND [State]=N'Boş')
    THROW 51005,N'Yatak uygun değil.',1;
  IF @Id IS NULL
  BEGIN
   IF @Action<>N'Gönder' OR @Version IS NOT NULL THROW 51004,N'Geçersiz talep.',1;
   INSERT yys.MoveRequest(PlacementId,BedId,AccountId,Reason,RequestedAt) VALUES(@PlacementId,@BedId,@actor,@Reason,@now);
   SET @Id=SCOPE_IDENTITY();
  END
  ELSE
  BEGIN
   IF @Version IS NULL OR @Version<>@current THROW 51003,N'Talep değişti.',1;
   IF @Action=N'Onaylandı'
   BEGIN
    UPDATE yys.Placement SET EndAt=@now WHERE Id=@PlacementId AND EndAt IS NULL;
    IF @@ROWCOUNT<>1 THROW 51003,N'Yerleştirme değişti.',1;
    INSERT yys.Placement(StayId,BedId,StartAt) VALUES(@stay,@BedId,@now);
    SET @new=SCOPE_IDENTITY();
   END;
   UPDATE yys.MoveRequest SET [Status]=@Action,ClosedBy=@actor,ClosedAt=@now,DecisionReason=@Reason,NewPlacementId=@new WHERE Id=@Id;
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
