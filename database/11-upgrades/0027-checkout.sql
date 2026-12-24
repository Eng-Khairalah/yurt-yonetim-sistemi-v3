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
               )) AS Leaves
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
DENY EXECUTE ON OBJECT::yys.usp_CheckOutFacts TO YysApp;
GO
CREATE OR ALTER PROCEDURE yys.usp_CheckOutPreview
    @StayId int, @Stamp binary(32)=NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @lock int,@now datetime2(3),@facts nvarchar(max);
        EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Shared',@LockOwner='Transaction',@LockTimeout=10000;
        IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
        SET @now=yys.LocalNow();
        EXEC yys.usp_CheckOutFacts @StayId,@now,@facts OUTPUT,@Stamp OUTPUT;
        COMMIT;
        SELECT @facts AS Facts,@Stamp AS Stamp;
    END TRY
    BEGIN CATCH
        IF XACT_STATE()<>0 ROLLBACK;
        THROW;
    END CATCH
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_CheckOut
    @StayId int, @ConfirmDebt bit=0, @Preview varbinary(max)=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @lock int,@now datetime2(3),@facts nvarchar(max),@stamp binary(32);
        EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
        IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
        SET @now=yys.LocalNow();
        EXEC yys.usp_CheckOutFacts @StayId,@now,@facts OUTPUT,@stamp OUTPUT;
        IF @Preview IS NULL OR DATALENGTH(@Preview)<>32 OR @stamp IS NULL OR @Preview<>@stamp
            THROW 51003,N'Ayrılış bilgileri değişti. Önizlemeyi yenileyip tekrar onaylayın.',1;
        IF ISNULL(@ConfirmDebt,0)=0 AND CONVERT(decimal(38,2),JSON_VALUE(@facts,'$.StayBalance'))>0
            THROW 51006,N'Ödenmemiş borcu onaylayın.',1;
        UPDATE yys.Placement SET EndAt=@now WHERE StayId=@StayId AND EndAt IS NULL;
        IF @@ROWCOUNT<>1 THROW 51003,N'Açık yerleştirme değişti.',1;
        UPDATE yys.Stay SET EndAt=@now WHERE Id=@StayId AND EndAt IS NULL;
        IF @@ROWCOUNT<>1 THROW 51003,N'Konaklama değişti.',1;
        COMMIT;
        SELECT @StayId AS Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE()<>0 ROLLBACK;
        THROW;
    END CATCH
END;
GO
