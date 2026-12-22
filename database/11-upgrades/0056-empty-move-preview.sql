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
            SELECT @name AS [Name],@label AS Label,@count AS LeaveCount,CONVERT(bit,IIF(EXISTS(SELECT 1 FROM OPENJSON(@move)),1,0)) AS PendingMove,@review AS NeedsReview,@stamp AS Stamp;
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
