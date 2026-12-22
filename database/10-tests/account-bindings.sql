-- Yalnız yalıtılmış ve tek etkin yurt müdürlü örnekte çalışır.
IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]%' OR @@TRANCOUNT<>0
    THROW 51970,N'Sınama bağlantısı gerekli.',1;
IF (SELECT COUNT(*) FROM yys.Account WHERE [Role]=N'Yönetici' AND Enabled=1)<>1
    OR EXISTS(SELECT 1 FROM yys.Account WHERE [Role] IN(N'Muhasebe',N'Operasyon') AND Enabled=1)
    THROW 51970,N'Örnek hesap kapsamı uygun değil.',2;
IF EXISTS(SELECT 1 FROM yys.Account a WHERE NOT EXISTS(
    SELECT 1 FROM yys.AccountAssignmentHistory h WHERE h.AccountId=a.Id AND h.AccountVersion=a.[Version]))
    THROW 51970,N'Geçmiş gözlemi eksik.',3;
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE yys.Account SET Enabled=0 WHERE [Role]=N'Yönetici' AND Enabled=1;
    THROW 51970,N'Son yönetici korunmadı.',4;
END TRY
BEGIN CATCH
    IF XACT_STATE()<>0 ROLLBACK;
    IF ERROR_NUMBER()<>51009 THROW;
END CATCH;
DECLARE @student int=(SELECT MIN(Id) FROM yys.Student WHERE Id NOT IN
    (SELECT StudentId FROM yys.Account WHERE StudentId IS NOT NULL));
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT yys.Account(StudentId,Username,PasswordHash,[Role],Enabled)
    VALUES(@student,N'bağ-sınama-1',N'Geçersiz',N'Öğrenci',0);
    INSERT yys.Account(StudentId,Username,PasswordHash,[Role],Enabled)
    VALUES(@student,N'bağ-sınama-2',N'Geçersiz',N'Öğrenci',0);
    THROW 51970,N'Öğrenci bağı tekrarlanabildi.',5;
END TRY
BEGIN CATCH
    IF XACT_STATE()<>0 ROLLBACK;
    IF ERROR_NUMBER()<>2601 OR ERROR_MESSAGE() NOT LIKE N'%UX_Account_Student%' THROW;
END CATCH;
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE yys.Account SET StudentId=@student WHERE [Role]=N'Yönetici';
    THROW 51970,N'Çift kimlik kabul edildi.',6;
END TRY
BEGIN CATCH
    IF XACT_STATE()<>0 ROLLBACK;
    IF ERROR_NUMBER()<>547 OR ERROR_MESSAGE() NOT LIKE N'%CK_Account_Identity%' THROW;
END CATCH;
SELECT N'Hesap bağları ve son yönetici doğrulandı.' AS Sonuc;
