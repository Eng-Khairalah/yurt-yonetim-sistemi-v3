IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]%' OR @@TRANCOUNT<>0
    THROW 51971,N'Yalıtılmış bağlantı gerekli.',1;
DECLARE @id int,@v binary(8),@actor int,@lock int;
SELECT TOP(1) @id=Id,@v=[Version] FROM yys.Account WHERE Enabled=1 AND [Role]=N'Yönetici' ORDER BY Id;
IF @id IS NULL THROW 51971,N'Yurt müdürü gerekli.',2;
EXEC sys.sp_set_session_context @key=N'AccountId',@value=@id;
IF EXISTS(SELECT 1 FROM yys.ActiveSession()) THROW 51971,N'Sürümsüz oturum kabul edildi.',3;
EXEC sys.sp_set_session_context @key=N'AccountVersion',@value=@v;
IF NOT EXISTS(SELECT 1 FROM yys.ActiveSession() WHERE Id=@id AND RoleLabel=N'Yurt Müdürü')
    THROW 51971,N'Etkin oturum çözülemedi.',4;
BEGIN TRANSACTION;
EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
EXEC yys.usp_RequireWrite N'Yönetim',@actor OUTPUT;
IF @actor IS NULL OR @actor<>@id THROW 51971,N'İşlem sahibi yanlış.',5;
UPDATE yys.Account SET Enabled=Enabled WHERE Id=@id;
IF EXISTS(SELECT 1 FROM yys.ActiveSession()) THROW 51971,N'Eski sürüm kabul edildi.',6;
BEGIN TRY
    EXEC yys.usp_RequireWrite N'Yönetim',@actor OUTPUT;
    THROW 51971,N'Eski yetki kullanıldı.',7;
END TRY
BEGIN CATCH
    IF XACT_STATE()<>0 ROLLBACK;
    IF ERROR_NUMBER()<>51015 THROW;
END CATCH;
EXECUTE AS USER=N'YysApp';
IF HAS_PERMS_BY_NAME(N'yys.vActiveIdentity',N'OBJECT',N'SELECT')=1
    OR HAS_PERMS_BY_NAME(N'yys.usp_RequireWrite',N'OBJECT',N'EXECUTE')=1
    THROW 51971,N'İç nesneye doğrudan erişilebildi.',8;
DECLARE @session TABLE(Id int,Username nvarchar(50),[Role] nvarchar(16),RoleLabel nvarchar(32),
    [Name] nvarchar(256),StaffId int,StudentId int,BlockId int,BlockName nvarchar(256),
    CanDecideLeave bit,CanDecideMove bit,[Version] binary(8),Unread int NULL);
INSERT @session EXEC yys.usp_Session;
REVERT;
IF NOT EXISTS(SELECT 1 FROM @session WHERE Id=@id) THROW 51971,N'Uygulama oturumu doğrulanamadı.',9;
SELECT N'Oturum sürümü ve yazma kilidi doğrulandı.' AS Sonuc;

-- BUG-20. Kendi binasındaki boş oda bile müdüre yatak tanımlama yetkisi vermez.
DECLARE @room int;
SELECT TOP(1) @id=a.Id,@v=a.[Version],@room=r.Id
FROM yys.Account a JOIN yys.Room r ON r.BlockId=a.BlockId
WHERE a.Enabled=1 AND a.[Role]=N'Bina Müdürü' AND r.Enabled=1 ORDER BY a.Id,r.Id;
IF @room IS NULL THROW 51971,N'Bina müdürü ve oda gerekli.',10;
EXEC sys.sp_set_session_context @key=N'AccountId',@value=@id;
EXEC sys.sp_set_session_context @key=N'AccountVersion',@value=@v;
EXECUTE AS USER=N'YysApp';
BEGIN TRY
    EXEC yys.usp_LocalBed @RoomId=@room,@Code=N'QA-ROLE';
    THROW 51971,N'Bina müdürü yatak ekledi.',11;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER()<>51015 OR @@TRANCOUNT<>0 THROW;
END CATCH;
REVERT;
PRINT N'BUG-20 bina müdürü kendi odasına yatak ekleyemedi.';
