-- M02. Yalnız bu çalışma için oluşturulan örnek kayıtlar üzerinde işlem yapar.
IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]_%' OR NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE [class]=0 AND [name]=N'YYS.Project'
      AND CONVERT(nvarchar(128),[value])=N'yurt-v3:67ac3c4d:'+DB_NAME()
) THROW 51962,N'Proje test veritabanı gerekli.',1;
IF @@TRANCOUNT<>0 OR (@@OPTIONS & 2)<>0
    THROW 51962,N'Açık ya da örtük işlem kabul edilmez.',2;
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @code nvarchar(12)=N'M02'+LEFT(REPLACE(CONVERT(nvarchar(36),NEWID()),N'-',N''),9);
DECLARE @first nvarchar(80)=@code+N' ilk', @saved nvarchar(80)=@code+N' güncel',
        @stale nvarchar(80)=@code+N' eski', @id int, @version binary(8), @after binary(8);

INSERT yys.Staff(Code,[Name]) VALUES(@code+N'X',N'Sürüm sınaması');
DECLARE @loginStaff int=SCOPE_IDENTITY();
INSERT yys.Account(StaffId,Username,PasswordHash,[Role])
VALUES(@loginStaff,@code,CONVERT(nvarchar(36),NEWID()),N'Yönetici');
DECLARE @actor int=SCOPE_IDENTITY();
-- Son müdürün korunması bağımsız sınamada da geçerli.
IF NOT EXISTS(SELECT 1 FROM yys.Account WHERE Id<>@actor AND [Role]=N'Yönetici' AND Enabled=1)
BEGIN
 INSERT yys.Staff(Code,[Name]) VALUES(@code+N'Y',N'İkinci yönetici');
 INSERT yys.Account(StaffId,Username,PasswordHash,[Role])
 VALUES(SCOPE_IDENTITY(),@code+N'Y',CONVERT(nvarchar(36),NEWID()),N'Yönetici');
END;
EXEC sys.sp_set_session_context @key=N'AccountId',@value=@actor;
DECLARE @loginVersion binary(8)=(SELECT [Version] FROM yys.Account WHERE Id=@actor);
EXEC sys.sp_set_session_context @key=N'AccountVersion',@value=@loginVersion;
EXEC yys.usp_Block @code,@first;
SELECT @id=Id, @version=[Version] FROM yys.[Block] WHERE [Name]=@first;
EXEC yys.usp_Block @code,@saved,@id,@version;
SET @after=(SELECT [Version] FROM yys.[Block] WHERE Id=@id AND [Name]=@saved);
IF @after IS NULL OR @version IS NULL OR @after=@version
    THROW 51962,N'Block güncellemesi doğrulanamadı.',3;
BEGIN TRY
    EXEC yys.usp_Block @code,@stale,@id,@version;
    THROW 51962,N'Block eski sürümle değiştirildi.',4;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER()<>51003 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;
BEGIN TRY
    EXEC yys.usp_Block @code,@stale,@id;
    THROW 51962,N'Block sürüm olmadan değiştirildi.',5;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER()<>51003 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;
IF NOT EXISTS(SELECT 1 FROM yys.[Block] WHERE Id=@id AND [Name]=@saved AND [Version]=@after)
   OR (SELECT COUNT(*) FROM yys.AuditEvent WHERE Entity=N'Block' AND RecordId=@id AND [Action]=N'UPDATE')<>1
    THROW 51962,N'Block kayıt veya işlem izi değişti.',6;

EXEC yys.usp_Staff @code,@first;
SELECT @id=Id, @version=[Version] FROM yys.[Staff] WHERE [Name]=@first;
EXEC yys.usp_Staff @code,@saved,@id,@version;
SET @after=(SELECT [Version] FROM yys.[Staff] WHERE Id=@id AND [Name]=@saved);
IF @after IS NULL OR @version IS NULL OR @after=@version
    THROW 51962,N'Staff güncellemesi doğrulanamadı.',7;
BEGIN TRY
    EXEC yys.usp_Staff @code,@stale,@id,@version;
    THROW 51962,N'Staff eski sürümle değiştirildi.',8;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER()<>51003 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;
BEGIN TRY
    EXEC yys.usp_Staff @code,@stale,@id;
    THROW 51962,N'Staff sürüm olmadan değiştirildi.',9;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER()<>51003 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;
IF NOT EXISTS(SELECT 1 FROM yys.[Staff] WHERE Id=@id AND [Name]=@saved AND [Version]=@after)
   OR (SELECT COUNT(*) FROM yys.AuditEvent WHERE Entity=N'Staff' AND RecordId=@id AND [Action]=N'UPDATE')<>1
    THROW 51962,N'Staff kayıt veya işlem izi değişti.',10;

EXEC yys.usp_Duty @first;
SELECT @id=Id, @version=[Version] FROM yys.[Duty] WHERE [Name]=@first;
EXEC yys.usp_Duty @saved,@id,@version;
SET @after=(SELECT [Version] FROM yys.[Duty] WHERE Id=@id AND [Name]=@saved);
IF @after IS NULL OR @version IS NULL OR @after=@version
    THROW 51962,N'Duty güncellemesi doğrulanamadı.',11;
BEGIN TRY
    EXEC yys.usp_Duty @stale,@id,@version;
    THROW 51962,N'Duty eski sürümle değiştirildi.',12;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER()<>51003 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;
BEGIN TRY
    EXEC yys.usp_Duty @stale,@id;
    THROW 51962,N'Duty sürüm olmadan değiştirildi.',13;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER()<>51003 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;
IF NOT EXISTS(SELECT 1 FROM yys.[Duty] WHERE Id=@id AND [Name]=@saved AND [Version]=@after)
   OR (SELECT COUNT(*) FROM yys.AuditEvent WHERE Entity=N'Duty' AND RecordId=@id AND [Action]=N'UPDATE')<>1
    THROW 51962,N'Duty kayıt veya işlem izi değişti.',14;

EXEC sys.sp_set_session_context @key=N'AccountId',@value=NULL;
UPDATE yys.Account SET Enabled=0 WHERE Id=@actor;
SELECT N'M02' AS Test, 3 AS Guncelleme, 6 AS Reddedilen, @@TRANCOUNT AS AcikIslem;
