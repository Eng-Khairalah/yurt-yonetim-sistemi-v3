CREATE OR ALTER PROCEDURE yys.usp_Room
    @BlockId int, @Number nvarchar(12), @Enabled bit=1,
    @Id int=NULL, @Version binary(8)=NULL, @InitialCapacity int=0
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @actor int, @current binary(8), @result int=@Id;
        EXEC yys.usp_EditActor N'Room', @actor OUTPUT;
        IF @InitialCapacity IS NULL OR @InitialCapacity NOT BETWEEN 0 AND 500
           OR (@Id IS NOT NULL AND @InitialCapacity<>0)
            THROW 51004,N'Başlangıç kapasitesini kontrol edin.',1;
        IF @Id IS NULL
        BEGIN
            IF @Version IS NOT NULL THROW 51004,N'Yeni kayıt için sürüm verilemez.',1;
            INSERT yys.[Room]([BlockId],[Number],[Enabled])
            VALUES(@BlockId,@Number,@Enabled);
            SET @result=SCOPE_IDENTITY();
            IF @InitialCapacity>0
            BEGIN
                ;WITH Beds AS (
                    SELECT 1 AS n
                    UNION ALL SELECT n+1 FROM Beds WHERE n<@InitialCapacity
                )
                INSERT yys.Bed(RoomId,Code,Enabled)
                SELECT @result,CONVERT(nvarchar(12),n),1 FROM Beds OPTION(MAXRECURSION 500);
            END;
        END
        ELSE
        BEGIN
            SELECT @current=[Version] FROM yys.[Room] WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id;
            IF @current IS NULL THROW 51001,N'Kayıt bulunamadı.',1;
            IF @Version IS NULL OR @current<>@Version
                THROW 51003,N'Kayıt başka bir kullanıcı tarafından değiştirildi.',1;
            IF EXISTS(
                SELECT [BlockId], CONVERT(varbinary(24),[Number]), [Enabled]
                FROM yys.[Room] WHERE Id=@Id
                EXCEPT
                SELECT @BlockId, CONVERT(varbinary(24),@Number), @Enabled
            )
            BEGIN
                UPDATE yys.[Room] SET [BlockId]=@BlockId, [Number]=@Number, [Enabled]=@Enabled
                WHERE Id=@Id AND [Version]=@Version;
                IF @@ROWCOUNT<>1 THROW 51003,N'Kayıt sürümü değişti.',1;
            END;
        END;
        COMMIT;
        SELECT @result AS Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE()<>0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO
