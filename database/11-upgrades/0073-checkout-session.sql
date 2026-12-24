CREATE OR ALTER PROCEDURE yys.usp_CheckOutFacts
    @StayId int, @At datetime2(3), @Facts nvarchar(max) OUTPUT, @Stamp binary(32) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    -- Önizleme paylaşımlı, kesin ayrılış özel işlem kilidi kullanır.
    DECLARE @actor int, @role nvarchar(16), @accountVersion binary(8);
    SELECT @actor=Id,@role=[Role],@accountVersion=[Version]
    FROM yys.ActiveSession() WHERE [Role]=N'Yönetici';
    IF @actor IS NULL THROW 51015,N'Bu işlem için yetkiniz yok.',1;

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
               (SELECT CONVERT(varchar(18),[Version],1) FROM yys.MoveRequest WHERE PlacementId=b.PlacementId AND ClosedAt IS NULL) AS MoveVersion,
               (SELECT [Status] FROM yys.InternetAccess WHERE StayId=s.Id AND EndedAt IS NULL) AS InternetStatus,
               (SELECT CONVERT(varchar(18),[Version],1) FROM yys.InternetAccess WHERE StayId=s.Id AND EndedAt IS NULL) AS InternetVersion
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
    SET @Stamp=HASHBYTES('SHA2_256',CONCAT(DB_NAME(),N'|',@actor,N'|',@role,N'|',CONVERT(varchar(18),@accountVersion,1),N'|',@Facts));
END;
GO
DENY EXECUTE ON OBJECT::yys.usp_CheckOutFacts TO YysApp;
GO
