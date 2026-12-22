-- M02. Mevcut satırlara da SQL Server birer sürüm atar. Arşivdeki geçişler korunur.
ALTER TABLE yys.[Block] ADD [Version] rowversion NOT NULL;
ALTER TABLE yys.[Staff] ADD [Version] rowversion NOT NULL;
ALTER TABLE yys.[Duty] ADD [Version] rowversion NOT NULL;
GO
CREATE OR ALTER PROCEDURE yys.usp_Block
    @Code nvarchar(12), @Name nvarchar(80), @Id int=NULL, @Version binary(8)=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @lock int, @result int;
        EXEC @lock=sys.sp_getapplock @Resource=N'yys:write', @LockMode='Exclusive',
            @LockOwner='Transaction', @LockTimeout=10000;
        IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
        IF @Id IS NULL
        BEGIN
            IF @Version IS NOT NULL THROW 51004,N'Yeni kayıt için sürüm verilemez.',1;
            INSERT yys.[Block]([Code],[Name]) VALUES(@Code,@Name);
            SET @result=SCOPE_IDENTITY();
        END
        ELSE
        BEGIN
            IF NOT EXISTS(SELECT 1 FROM yys.[Block] WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id)
                THROW 51001,N'Kayıt bulunamadı.',1;
            UPDATE yys.[Block] SET [Code]=@Code,[Name]=@Name
            WHERE Id=@Id AND [Version]=@Version;
            IF @@ROWCOUNT<>1 THROW 51003,N'Kayıt başka bir kullanıcı tarafından değiştirildi.',1;
            SET @result=@Id;
        END;
        INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
        VALUES(TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')),N'Block',@result,IIF(@Id IS NULL,N'INSERT',N'UPDATE'));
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
    @Code nvarchar(20), @Name nvarchar(100), @Id int=NULL, @Version binary(8)=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @lock int, @result int;
        EXEC @lock=sys.sp_getapplock @Resource=N'yys:write', @LockMode='Exclusive',
            @LockOwner='Transaction', @LockTimeout=10000;
        IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
        IF @Id IS NULL
        BEGIN
            IF @Version IS NOT NULL THROW 51004,N'Yeni kayıt için sürüm verilemez.',1;
            INSERT yys.[Staff]([Code],[Name]) VALUES(@Code,@Name);
            SET @result=SCOPE_IDENTITY();
        END
        ELSE
        BEGIN
            IF NOT EXISTS(SELECT 1 FROM yys.[Staff] WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id)
                THROW 51001,N'Kayıt bulunamadı.',1;
            UPDATE yys.[Staff] SET [Code]=@Code,[Name]=@Name
            WHERE Id=@Id AND [Version]=@Version;
            IF @@ROWCOUNT<>1 THROW 51003,N'Kayıt başka bir kullanıcı tarafından değiştirildi.',1;
            SET @result=@Id;
        END;
        INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
        VALUES(TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')),N'Staff',@result,IIF(@Id IS NULL,N'INSERT',N'UPDATE'));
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
    @Name nvarchar(80), @Id int=NULL, @Version binary(8)=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @lock int, @result int;
        EXEC @lock=sys.sp_getapplock @Resource=N'yys:write', @LockMode='Exclusive',
            @LockOwner='Transaction', @LockTimeout=10000;
        IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
        IF @Id IS NULL
        BEGIN
            IF @Version IS NOT NULL THROW 51004,N'Yeni kayıt için sürüm verilemez.',1;
            INSERT yys.[Duty]([Name]) VALUES(@Name);
            SET @result=SCOPE_IDENTITY();
        END
        ELSE
        BEGIN
            IF NOT EXISTS(SELECT 1 FROM yys.[Duty] WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id)
                THROW 51001,N'Kayıt bulunamadı.',1;
            UPDATE yys.[Duty] SET [Name]=@Name
            WHERE Id=@Id AND [Version]=@Version;
            IF @@ROWCOUNT<>1 THROW 51003,N'Kayıt başka bir kullanıcı tarafından değiştirildi.',1;
            SET @result=@Id;
        END;
        INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
        VALUES(TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')),N'Duty',@result,IIF(@Id IS NULL,N'INSERT',N'UPDATE'));
        COMMIT;
        SELECT @result AS Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE()<>0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO
