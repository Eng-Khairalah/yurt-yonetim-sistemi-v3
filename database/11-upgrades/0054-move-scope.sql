-- H02 • Önizleme ve kesin ayrılış aynı yetki ve sonuç kümesini kullanır.
-- Uygulama yardımcı yordamı çağıramaz. İşlemi ve kilidi dıştaki yordam yönetir.
CREATE OR ALTER PROCEDURE yys.usp_CheckOutFacts
    @StayId int, @At datetime2(3), @Facts nvarchar(max) OUTPUT, @Stamp binary(32) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @actor int=TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')), @role nvarchar(16);
    SELECT @role=[Role] FROM yys.Account WHERE Id=@actor AND Enabled=1;
    IF @role IS NULL OR @role NOT IN (N'Yönetici',N'Operasyon')
        THROW 51015,N'Bu işlem için yetkiniz yok.',1;

    -- Sıralı kimlik ve sürümler, toplam sayı aynı kalsa da izin değişimini yakalar.
    -- Zaman koşulu tr_Stay ile aynı. Saatin kendisi özetin parçası değildir.
    SET @Facts=(
        SELECT s.Id AS StayId,s.StudentId,s.StartAt,b.PlacementId,b.BedId,b.BlockId,
               b.BlockCode,b.RoomNumber,b.BedCode,b.Label,
               ISNULL(m.StayBalance,0) AS StayBalance,ISNULL(m.Balance,0) AS Balance,
               JSON_QUERY((
                   SELECT l.Id,l.[Status],l.StartAt,l.EndAt,CONVERT(binary(8),l.[Version]) AS [Version]
                   FROM yys.LeaveRequest l
                   WHERE l.StayId=s.Id AND (l.[Status] IN (N'Taslak',N'Bekliyor')
                         OR (l.[Status]=N'Onaylandı' AND l.EndAt>@At))
                   ORDER BY l.Id FOR JSON PATH
               )) AS Leaves,
               (SELECT Id FROM yys.MoveRequest WHERE PlacementId=b.PlacementId AND ClosedAt IS NULL) AS MoveId,
               (SELECT CONVERT(varchar(18),[Version],1) FROM yys.MoveRequest WHERE PlacementId=b.PlacementId AND ClosedAt IS NULL) AS MoveVersion
        FROM yys.Stay s
        JOIN yys.vBeds b ON b.StayId=s.Id
        CROSS APPLY (
            SELECT SUM(CASE WHEN v.StayId=@StayId THEN v.Balance ELSE 0 END) AS StayBalance,
                   SUM(v.Balance) AS Balance
            FROM yys.vBalances v WHERE v.StudentId=s.StudentId
        ) m
        WHERE s.Id=@StayId AND s.EndAt IS NULL
        FOR JSON PATH,WITHOUT_ARRAY_WRAPPER
    );
    IF NULLIF(@Facts,N'') IS NULL THROW 51003,N'Konaklama veya yerleştirme güncel değil.',1;
    SET @Stamp=HASHBYTES('SHA2_256',CONCAT(DB_NAME(),N'|',@actor,N'|',@role,N'|',@Facts));
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_LocalDeparture
    @PlacementId int, @Commit bit=0, @Reason nvarchar(400)=NULL, @Preview varbinary(max)=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @lock int,@actor int,@block int,@stay int,@now datetime2(3),@label nvarchar(512),
                @name nvarchar(256),@count int,@review bit,@stamp binary(32),@version binary(8);
        EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
        IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
        SELECT @block=BlockId,@version=[Version] FROM yys.ActiveSession() WHERE [Role]=N'Bina Müdürü';
        IF @block IS NULL THROW 51015,N'Bina yetkisi gerekli.',1;
        SELECT @stay=v.StayId,@label=v.Label,@name=CONCAT(s.FirstName,N' ',s.LastName)
        FROM yys.vBeds v JOIN yys.Student s ON s.Id=v.StudentId
        WHERE v.PlacementId=@PlacementId AND v.BlockId=@block;
        IF @stay IS NULL THROW 51015,N'Yetkili olduğunuz bir yerleştirme seçin.',1;
        EXEC yys.usp_RequireWrite N'Ayrılış',@actor OUTPUT,@TargetBlockId=@block;
        IF EXISTS(SELECT 1 FROM yys.DepartureRequest WHERE PlacementId=@PlacementId)
            THROW 51009,N'Talep zaten iletildi.',1;
        SET @now=yys.LocalNow();
        SET @review=IIF(EXISTS(SELECT 1 FROM yys.vBalances WHERE StayId=@stay AND Balance>0),1,0);
        DECLARE @leaves nvarchar(max)=(SELECT Id,[Version] FROM yys.LeaveRequest WHERE StayId=@stay
            AND ([Status] IN(N'Taslak',N'Bekliyor') OR ([Status]=N'Onaylandı' AND EndAt>@now))
            ORDER BY Id FOR JSON PATH);
        SELECT @count=COUNT(*) FROM OPENJSON(@leaves);
        DECLARE @move nvarchar(max)=(SELECT Id,[Version] FROM yys.MoveRequest WHERE PlacementId=@PlacementId AND ClosedAt IS NULL FOR JSON PATH);
        SET @stamp=HASHBYTES('SHA2_256',CONCAT(DB_NAME(),N'|',@actor,N'|',CONVERT(varchar(18),@version,1),
            N'|',@PlacementId,N'|',@name,N'|',@label,N'|',@leaves,N'|',@move,N'|',@review));
        IF @Commit=0
        BEGIN
            COMMIT;
            SELECT @name AS [Name],@label AS Label,@count AS LeaveCount,CONVERT(bit,IIF(@move=N'[]',0,1)) AS PendingMove,@review AS NeedsReview,@stamp AS Stamp;
            RETURN;
        END;
        IF @Preview IS NULL OR DATALENGTH(@Preview)<>32 OR @Preview<>@stamp
            THROW 51003,N'Önizlemeyi yenileyin.',1;
        IF NULLIF(LTRIM(RTRIM(@Reason)),N'') IS NULL THROW 51004,N'Gerekçe gerekli.',1;
        INSERT yys.DepartureRequest(PlacementId,AccountId,Reason,RequestedAt,Escalated,ClosedAt,ClosedBy,Outcome)
        VALUES(@PlacementId,@actor,@Reason,@now,@review,IIF(@review=0,@now,NULL),
            IIF(@review=0,@actor,NULL),IIF(@review=0,N'Ayrıldı',NULL));
        DECLARE @id int=SCOPE_IDENTITY();
        INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
        VALUES(@actor,N'DepartureRequest',@id,IIF(@review=1,N'İletildi',N'Ayrıldı'));
        IF @review=0
        BEGIN
            UPDATE yys.Placement SET EndAt=@now WHERE Id=@PlacementId AND EndAt IS NULL;
            IF @@ROWCOUNT<>1 THROW 51003,N'Yerleştirme değişti.',1;
            UPDATE yys.Stay SET EndAt=@now WHERE Id=@stay AND EndAt IS NULL;
            IF @@ROWCOUNT<>1 THROW 51003,N'Konaklama değişti.',1;
        END;
        COMMIT;
        SELECT @id AS Id,@review AS Pending;
    END TRY
    BEGIN CATCH
        IF XACT_STATE()<>0 ROLLBACK;
        THROW;
    END CATCH
END;
GO
CREATE OR ALTER FUNCTION yys.MyNotifications()
RETURNS TABLE AS RETURN (
 SELECT n.Id,n.Topic,n.Message,n.CreatedAt,n.ReadAt
 FROM yys.Notification n JOIN yys.ActiveSession() a ON a.Id=n.AccountId
 WHERE (n.StudentId=a.StudentId OR n.StaffId=a.StaffId)
   AND (n.BlockId=a.BlockId OR (n.BlockId IS NULL AND a.BlockId IS NULL))
   AND (a.BlockId IS NULL OR n.Topic<>N'İzin' OR a.CanDecideLeave=1)
   AND (a.BlockId IS NULL OR n.Topic<>N'Taşıma' OR a.CanDecideMove=1)
);
GO
CREATE OR ALTER PROCEDURE yys.usp_Moves @Page int
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @student int,@block int,@actor int,@role nvarchar(16),@placement int;
 SELECT @actor=Id,@student=StudentId,@block=BlockId,@role=[Role] FROM yys.ActiveSession()
 WHERE [Role] IN(N'Yönetici',N'Öğrenci') OR ([Role]=N'Bina Müdürü' AND CanDecideMove=1);
 IF @actor IS NULL THROW 51015,N'Talep listesine erişilemiyor.',1;
 SELECT @placement=PlacementId FROM yys.vBeds WHERE StudentId=@student;
 SELECT @placement AS PlacementId;
 SELECT m.Id,m.[Version],m.[Status],m.Reason,m.RequestedAt,m.ClosedAt,m.DecisionReason,
        a.Label AS SourceLabel,b.Label AS TargetLabel,CONCAT(s.FirstName,N' ',s.LastName) AS StudentName,
        CONVERT(bit,IIF(b.[State]=N'Boş',1,0)) AS Available,COUNT(*) OVER() AS Total
 FROM yys.MoveRequest m JOIN yys.Placement p ON p.Id=m.PlacementId
 JOIN yys.Stay t ON t.Id=p.StayId JOIN yys.Student s ON s.Id=t.StudentId
 JOIN yys.vBeds a ON a.BedId=p.BedId JOIN yys.vBeds b ON b.BedId=m.BedId
 WHERE t.StudentId=@student OR @role=N'Yönetici'
   OR (a.BlockId=@block AND b.BlockId=@block AND a.PlacementId=p.Id AND m.ClosedAt IS NULL)
 ORDER BY CASE WHEN m.ClosedAt IS NULL THEN 0 ELSE 1 END,m.Id DESC
 OFFSET (CONVERT(bigint,@Page)-1)*20 ROWS FETCH NEXT 20 ROWS ONLY;
 SELECT BedId,Label FROM yys.vBeds WHERE @placement IS NOT NULL AND [State]=N'Boş'
 ORDER BY Label,BedId;
END;
GO
