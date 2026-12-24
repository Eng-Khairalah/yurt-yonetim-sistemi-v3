-- AUTH1–3 • Kimlik bağı doğrulandıktan sonra oturum ve işlem aynı kapsamı kullanır.
CREATE OR ALTER VIEW yys.vActiveIdentity
AS
SELECT a.Id,a.Username,a.[Role],
       CASE a.[Role] WHEN N'Yönetici' THEN N'Yurt Müdürü' ELSE a.[Role] END AS RoleLabel,
       CASE WHEN a.StudentId IS NOT NULL THEN CONCAT(s.FirstName,N' ',s.LastName) ELSE f.[Name] END AS [Name],
       a.StaffId,a.StudentId,a.BlockId,b.[Name] AS BlockName,
       a.CanDecideLeave,a.CanDecideMove,a.[Version]
FROM yys.Account a
LEFT JOIN yys.Staff f ON f.Id=a.StaffId
LEFT JOIN yys.Student s ON s.Id=a.StudentId
LEFT JOIN yys.[Block] b ON b.Id=a.BlockId
WHERE a.Enabled=1 AND (
    (a.[Role]=N'Yönetici' AND f.Id IS NOT NULL AND a.StudentId IS NULL AND a.BlockId IS NULL)
 OR (a.[Role]=N'Bina Müdürü' AND f.Id IS NOT NULL AND a.StudentId IS NULL AND b.Id IS NOT NULL)
 OR (a.[Role]=N'Öğrenci' AND s.Id IS NOT NULL AND a.StaffId IS NULL AND a.BlockId IS NULL)
);
GO
DENY SELECT ON OBJECT::yys.vActiveIdentity TO YysApp;
GO
-- Parola özeti yalnız sunucunun giriş denetiminde kullanılır.
CREATE OR ALTER PROCEDURE yys.usp_Account @Username nvarchar(50)
AS
BEGIN
    SET NOCOUNT ON;
    SELECT i.Id,i.Username,i.[Role],i.RoleLabel,i.[Name],i.StaffId,i.StudentId,i.BlockId,
           i.BlockName,i.CanDecideLeave,i.CanDecideMove,i.[Version],a.PasswordHash
    FROM yys.vActiveIdentity i JOIN yys.Account a ON a.Id=i.Id WHERE i.Username=@Username;
END;
GO

CREATE OR ALTER FUNCTION yys.ActiveSession()
RETURNS TABLE
AS RETURN
(
    SELECT Id,Username,[Role],RoleLabel,[Name],StaffId,StudentId,BlockId,BlockName,CanDecideLeave,CanDecideMove,[Version]
    FROM yys.vActiveIdentity
    WHERE Id=TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId'))
      AND SQL_VARIANT_PROPERTY(SESSION_CONTEXT(N'AccountVersion'),'BaseType') IN(N'binary',N'varbinary')
      AND DATALENGTH(TRY_CONVERT(varbinary(8000),SESSION_CONTEXT(N'AccountVersion')))=8
      AND [Version]=TRY_CONVERT(binary(8),SESSION_CONTEXT(N'AccountVersion'))
);
GO
DENY SELECT ON OBJECT::yys.ActiveSession TO YysApp;
GO
CREATE OR ALTER PROCEDURE yys.usp_Session
AS
BEGIN
    SET NOCOUNT ON;
    SELECT Id,Username,[Role],RoleLabel,[Name],StaffId,StudentId,BlockId,BlockName,CanDecideLeave,CanDecideMove,[Version]
    FROM yys.ActiveSession();
END;
GO

-- Yalnız dış işlemin sahibi çağırır. Nesne kimlikleri istekten gelse de kapsam
-- aşağıdaki parametrelere kilit altındaki ilişkilerden çözülerek aktarılmalıdır.
CREATE OR ALTER PROCEDURE yys.usp_RequireWrite
    @Policy nvarchar(20), @Actor int OUTPUT,
    @TargetBlockId int=NULL, @TargetStudentId int=NULL, @DestinationBlockId int=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>1 OR XACT_STATE()<>1 OR
       ISNULL(APPLOCK_MODE(N'public',N'yys:write',N'Transaction'),N'NoLock')<>N'Exclusive'
        THROW 51011,N'Yazma işlemi ve kilit gerekli.',1;
    DECLARE @role nvarchar(16),@student int,@block int,@leave bit,@move bit;
    SET @Actor=NULL;
    SELECT @Actor=Id,@role=[Role],@student=StudentId,@block=BlockId,
           @leave=CanDecideLeave,@move=CanDecideMove
    FROM yys.ActiveSession();
    IF @Actor IS NULL THROW 51015,N'Oturum değişti. Yeniden giriş yapın.',1;
    IF @role=N'Yönetici' AND @Policy IN(N'Yönetim',N'Yatak',N'Kayıt',N'Ayrılış',N'İzin kararı',N'Taşıma kararı') RETURN;
    IF @role=N'Öğrenci' AND @Policy=N'Öğrenci' AND @student=@TargetStudentId RETURN;
    IF @role=N'Bina Müdürü' AND @block=@TargetBlockId AND (
        @Policy IN(N'Yatak',N'Kayıt',N'Ayrılış')
        OR (@Policy=N'İzin kararı' AND @leave=1)
        OR (@Policy=N'Taşıma kararı' AND @move=1 AND @block=@DestinationBlockId)
    ) RETURN;
    THROW 51015,N'Bu işlem için yetkiniz yok.',1;
END;
GO
DENY EXECUTE ON OBJECT::yys.usp_RequireWrite TO YysApp;
GO

CREATE OR ALTER PROCEDURE yys.usp_ManageAccount
    @Action nvarchar(20), @Id int=NULL, @Version binary(8)=NULL,
    @Username nvarchar(50)=NULL, @PasswordHash nvarchar(512)=NULL,
    @StaffId int=NULL, @StudentId int=NULL, @Role nvarchar(16)=NULL, @BlockId int=NULL,
    @CanDecideLeave bit=NULL, @CanDecideMove bit=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @lock int,@actor int,@current binary(8),@oldRole nvarchar(16),@oldBlock int,
                @enabled bit,@result int=@Id,@saved binary(8);
        EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',
            @LockOwner='Transaction',@LockTimeout=10000;
        IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
        EXEC yys.usp_RequireWrite N'Yönetim',@actor OUTPUT;
        IF @Action IS NULL OR @Action NOT IN(N'Yeni',N'Atama',N'Yetki',N'Askıya al',N'Etkinleştir',N'Parola')
            THROW 51004,N'Geçerli bir hesap işlemi seçin.',1;
        IF @Action IN(N'Yeni',N'Atama') AND (@Role IS NULL OR @Role NOT IN(N'Yönetici',N'Bina Müdürü',N'Öğrenci')
           OR (@Role=N'Bina Müdürü' AND @BlockId IS NULL) OR (@Role<>N'Bina Müdürü' AND @BlockId IS NOT NULL))
            THROW 51004,N'Rol ve bina seçimini kontrol edin.',1;
        IF @Action=N'Yeni'
        BEGIN
            IF @Id IS NOT NULL OR @Version IS NOT NULL OR @Username IS NULL OR @PasswordHash IS NULL
               OR @CanDecideLeave IS NOT NULL OR @CanDecideMove IS NOT NULL
                THROW 51004,N'Yeni hesap için kişi ve erişim bilgileri gerekli. Yetki ayrıca verilir.',1;
            INSERT yys.Account(Username,PasswordHash,StaffId,StudentId,[Role],BlockId)
            VALUES(@Username,@PasswordHash,@StaffId,@StudentId,@Role,@BlockId);
            SET @result=SCOPE_IDENTITY();
        END
        ELSE
        BEGIN
            IF @Id=@actor THROW 51015,N'Kendi hesabınızı yönetim ekranından değiştiremezsiniz.',1;
            IF @StaffId IS NOT NULL OR @StudentId IS NOT NULL OR @Username IS NOT NULL
                THROW 51004,N'Kişi bağı ve kullanıcı adı değiştirilemez.',1;
            SELECT @current=[Version],@oldRole=[Role],@oldBlock=BlockId,@enabled=Enabled
            FROM yys.Account WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id;
            IF @current IS NULL THROW 51001,N'Hesap bulunamadı.',1;
            IF @Version IS NULL OR @Version<>@current THROW 51003,N'Hesap değişti. Bilgileri yenileyin.',1;
            IF @Action=N'Atama'
            BEGIN
                IF @oldRole=N'Öğrenci' OR @Role=N'Öğrenci' THROW 51009,N'Öğrenci bağı değiştirilemez.',1;
                -- Yeni bina öncekinin karar yetkilerini miras almaz.
                IF EXISTS(SELECT @oldRole,@oldBlock EXCEPT SELECT @Role,@BlockId)
                    UPDATE yys.Account SET [Role]=@Role,BlockId=@BlockId,CanDecideLeave=0,CanDecideMove=0 WHERE Id=@Id;
            END
            ELSE IF @Action=N'Yetki'
            BEGIN
                IF @oldRole<>N'Bina Müdürü' OR @CanDecideLeave IS NULL OR @CanDecideMove IS NULL
                    THROW 51004,N'Bir bina müdürü ve iki bağımsız yetki seçin.',1;
                UPDATE yys.Account SET CanDecideLeave=@CanDecideLeave,CanDecideMove=@CanDecideMove
                WHERE Id=@Id AND (CanDecideLeave<>@CanDecideLeave OR CanDecideMove<>@CanDecideMove);
            END
            ELSE IF @Action=N'Parola'
            BEGIN
                IF @PasswordHash IS NULL THROW 51004,N'Yeni parola özeti gerekli.',1;
                UPDATE yys.Account SET PasswordHash=@PasswordHash
                WHERE Id=@Id AND CONVERT(varbinary(1024),PasswordHash)<>CONVERT(varbinary(1024),@PasswordHash);
            END
            ELSE IF @Action=N'Etkinleştir'
            BEGIN
                IF @oldRole IN(N'Operasyon',N'Muhasebe') THROW 51009,N'Önce geçerli bir rol atayın.',1;
                IF @enabled=0 UPDATE yys.Account SET Enabled=1 WHERE Id=@Id;
            END
            ELSE IF @enabled=1 UPDATE yys.Account SET Enabled=0 WHERE Id=@Id;
        END;
        SELECT @saved=[Version] FROM yys.Account WHERE Id=@result;
        COMMIT;
        SELECT @result AS Id,@saved AS [Version];
    END TRY
    BEGIN CATCH
        IF XACT_STATE()<>0 ROLLBACK;
        THROW;
    END CATCH
END;
GO
