-- M04 • İzin ve sürüm doğrulanmadan aynı değerler de kabul edilmez.
-- İşlem dış yordamındır. Yetki denetimi tüm yazmalarla aynı kilit altında çalışır.
CREATE OR ALTER PROCEDURE yys.usp_EditActor
    @Entity sysname, @Actor int OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>1 THROW 51011,N'Düzenleme işlemi gerekli.',1;
    DECLARE @lock int;
    EXEC @lock=sys.sp_getapplock @Resource=N'yys:write', @LockMode='Exclusive',
        @LockOwner='Transaction', @LockTimeout=10000;
    IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;

    SET @Actor=TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId'));

    IF NOT EXISTS(
        SELECT 1 FROM yys.Account WITH(HOLDLOCK)
        WHERE Id=@Actor AND Enabled=1 AND (
            [Role]=N'Yönetici' OR
            ([Role]=N'Operasyon' AND @Entity IN(N'Student',N'Block',N'Room',N'Bed'))
        )
    ) THROW 51015,N'Bu kaydı düzenleme yetkiniz yok.',1;
END;
GO
DENY EXECUTE ON OBJECT::yys.usp_EditActor TO YysApp;
GO
-- EXCEPT iki NULL değerini eşit kabul eder. Metinlerde büyük harf farkı dahil
-- tam eşitlik için ikili gösterim kullanılır. Oda ve yatak izini tetikleyici yazar.
CREATE OR ALTER PROCEDURE yys.usp_Student
    @Number nvarchar(20), @FirstName nvarchar(60), @LastName nvarchar(60), @BirthDate date, @Phone nvarchar(24)=NULL,
    @Id int=NULL, @Version binary(8)=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @actor int, @current binary(8), @result int=@Id, @changed bit=0;
        EXEC yys.usp_EditActor N'Student', @actor OUTPUT;
        IF @Id IS NULL
        BEGIN
            IF @Version IS NOT NULL THROW 51004,N'Yeni kayıt için sürüm verilemez.',1;
            INSERT yys.[Student]([Number],[FirstName],[LastName],[BirthDate],[Phone])
            VALUES(@Number,@FirstName,@LastName,@BirthDate,@Phone);
            SET @result=SCOPE_IDENTITY();
            SET @changed=1;
        END
        ELSE
        BEGIN
            SELECT @current=[Version] FROM yys.[Student] WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id;
            IF @current IS NULL THROW 51001,N'Kayıt bulunamadı.',1;
            IF @Version IS NULL OR @current<>@Version
                THROW 51003,N'Kayıt başka bir kullanıcı tarafından değiştirildi.',1;
            IF EXISTS(
                SELECT CONVERT(varbinary(40),[Number]), CONVERT(varbinary(120),[FirstName]), CONVERT(varbinary(120),[LastName]), [BirthDate], CONVERT(varbinary(48),[Phone])
                FROM yys.[Student] WHERE Id=@Id
                EXCEPT
                SELECT CONVERT(varbinary(40),@Number), CONVERT(varbinary(120),@FirstName), CONVERT(varbinary(120),@LastName), @BirthDate, CONVERT(varbinary(48),@Phone)
            )
            BEGIN
                UPDATE yys.[Student] SET [Number]=@Number, [FirstName]=@FirstName, [LastName]=@LastName, [BirthDate]=@BirthDate, [Phone]=@Phone
                WHERE Id=@Id AND [Version]=@Version;
                IF @@ROWCOUNT<>1 THROW 51003,N'Kayıt sürümü değişti.',1;
                SET @changed=1;
            END;
        END;
        IF @changed=1
            INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
            VALUES(@actor,N'Student',@result,IIF(@Id IS NULL,N'INSERT',N'UPDATE'));
        COMMIT;
        SELECT @result AS Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE()<>0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Block
    @Code nvarchar(12), @Name nvarchar(80),
    @Id int=NULL, @Version binary(8)=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @actor int, @current binary(8), @result int=@Id, @changed bit=0;
        EXEC yys.usp_EditActor N'Block', @actor OUTPUT;
        IF @Id IS NULL
        BEGIN
            IF @Version IS NOT NULL THROW 51004,N'Yeni kayıt için sürüm verilemez.',1;
            INSERT yys.[Block]([Code],[Name])
            VALUES(@Code,@Name);
            SET @result=SCOPE_IDENTITY();
            SET @changed=1;
        END
        ELSE
        BEGIN
            SELECT @current=[Version] FROM yys.[Block] WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id;
            IF @current IS NULL THROW 51001,N'Kayıt bulunamadı.',1;
            IF @Version IS NULL OR @current<>@Version
                THROW 51003,N'Kayıt başka bir kullanıcı tarafından değiştirildi.',1;
            IF EXISTS(
                SELECT CONVERT(varbinary(24),[Code]), CONVERT(varbinary(160),[Name])
                FROM yys.[Block] WHERE Id=@Id
                EXCEPT
                SELECT CONVERT(varbinary(24),@Code), CONVERT(varbinary(160),@Name)
            )
            BEGIN
                UPDATE yys.[Block] SET [Code]=@Code, [Name]=@Name
                WHERE Id=@Id AND [Version]=@Version;
                IF @@ROWCOUNT<>1 THROW 51003,N'Kayıt sürümü değişti.',1;
                SET @changed=1;
            END;
        END;
        IF @changed=1
            INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
            VALUES(@actor,N'Block',@result,IIF(@Id IS NULL,N'INSERT',N'UPDATE'));
        COMMIT;
        SELECT @result AS Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE()<>0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Room
    @BlockId int, @Number nvarchar(12), @Enabled bit=1,
    @Id int=NULL, @Version binary(8)=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @actor int, @current binary(8), @result int=@Id;
        EXEC yys.usp_EditActor N'Room', @actor OUTPUT;
        IF @Id IS NULL
        BEGIN
            IF @Version IS NOT NULL THROW 51004,N'Yeni kayıt için sürüm verilemez.',1;
            INSERT yys.[Room]([BlockId],[Number],[Enabled])
            VALUES(@BlockId,@Number,@Enabled);
            SET @result=SCOPE_IDENTITY();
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
CREATE OR ALTER PROCEDURE yys.usp_Bed
    @RoomId int, @Code nvarchar(12), @Enabled bit=1,
    @Id int=NULL, @Version binary(8)=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @actor int, @current binary(8), @result int=@Id;
        EXEC yys.usp_EditActor N'Bed', @actor OUTPUT;
        IF @Id IS NULL
        BEGIN
            IF @Version IS NOT NULL THROW 51004,N'Yeni kayıt için sürüm verilemez.',1;
            INSERT yys.[Bed]([RoomId],[Code],[Enabled])
            VALUES(@RoomId,@Code,@Enabled);
            SET @result=SCOPE_IDENTITY();
        END
        ELSE
        BEGIN
            SELECT @current=[Version] FROM yys.[Bed] WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id;
            IF @current IS NULL THROW 51001,N'Kayıt bulunamadı.',1;
            IF @Version IS NULL OR @current<>@Version
                THROW 51003,N'Kayıt başka bir kullanıcı tarafından değiştirildi.',1;
            IF EXISTS(
                SELECT [RoomId], CONVERT(varbinary(24),[Code]), [Enabled]
                FROM yys.[Bed] WHERE Id=@Id
                EXCEPT
                SELECT @RoomId, CONVERT(varbinary(24),@Code), @Enabled
            )
            BEGIN
                UPDATE yys.[Bed] SET [RoomId]=@RoomId, [Code]=@Code, [Enabled]=@Enabled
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
CREATE OR ALTER PROCEDURE yys.usp_Staff
    @Code nvarchar(20), @Name nvarchar(100),
    @Id int=NULL, @Version binary(8)=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @actor int, @current binary(8), @result int=@Id, @changed bit=0;
        EXEC yys.usp_EditActor N'Staff', @actor OUTPUT;
        IF @Id IS NULL
        BEGIN
            IF @Version IS NOT NULL THROW 51004,N'Yeni kayıt için sürüm verilemez.',1;
            INSERT yys.[Staff]([Code],[Name])
            VALUES(@Code,@Name);
            SET @result=SCOPE_IDENTITY();
            SET @changed=1;
        END
        ELSE
        BEGIN
            SELECT @current=[Version] FROM yys.[Staff] WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id;
            IF @current IS NULL THROW 51001,N'Kayıt bulunamadı.',1;
            IF @Version IS NULL OR @current<>@Version
                THROW 51003,N'Kayıt başka bir kullanıcı tarafından değiştirildi.',1;
            IF EXISTS(
                SELECT CONVERT(varbinary(40),[Code]), CONVERT(varbinary(200),[Name])
                FROM yys.[Staff] WHERE Id=@Id
                EXCEPT
                SELECT CONVERT(varbinary(40),@Code), CONVERT(varbinary(200),@Name)
            )
            BEGIN
                UPDATE yys.[Staff] SET [Code]=@Code, [Name]=@Name
                WHERE Id=@Id AND [Version]=@Version;
                IF @@ROWCOUNT<>1 THROW 51003,N'Kayıt sürümü değişti.',1;
                SET @changed=1;
            END;
        END;
        IF @changed=1
            INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
            VALUES(@actor,N'Staff',@result,IIF(@Id IS NULL,N'INSERT',N'UPDATE'));
        COMMIT;
        SELECT @result AS Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE()<>0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Duty
    @Name nvarchar(80),
    @Id int=NULL, @Version binary(8)=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @actor int, @current binary(8), @result int=@Id, @changed bit=0;
        EXEC yys.usp_EditActor N'Duty', @actor OUTPUT;
        IF @Id IS NULL
        BEGIN
            IF @Version IS NOT NULL THROW 51004,N'Yeni kayıt için sürüm verilemez.',1;
            INSERT yys.[Duty]([Name])
            VALUES(@Name);
            SET @result=SCOPE_IDENTITY();
            SET @changed=1;
        END
        ELSE
        BEGIN
            SELECT @current=[Version] FROM yys.[Duty] WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id;
            IF @current IS NULL THROW 51001,N'Kayıt bulunamadı.',1;
            IF @Version IS NULL OR @current<>@Version
                THROW 51003,N'Kayıt başka bir kullanıcı tarafından değiştirildi.',1;
            IF EXISTS(
                SELECT CONVERT(varbinary(160),[Name])
                FROM yys.[Duty] WHERE Id=@Id
                EXCEPT
                SELECT CONVERT(varbinary(160),@Name)
            )
            BEGIN
                UPDATE yys.[Duty] SET [Name]=@Name
                WHERE Id=@Id AND [Version]=@Version;
                IF @@ROWCOUNT<>1 THROW 51003,N'Kayıt sürümü değişti.',1;
                SET @changed=1;
            END;
        END;
        IF @changed=1
            INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
            VALUES(@actor,N'Duty',@result,IIF(@Id IS NULL,N'INSERT',N'UPDATE'));
        COMMIT;
        SELECT @result AS Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE()<>0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO
