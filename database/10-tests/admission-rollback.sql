-- Yalnız Test.ps1 tarafından oluşturulan boş başlangıçlı SQL hedefinde kullanılır.
IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]%[_]Sql' OR @@TRANCOUNT<>0
 THROW 51940,N'Yalıtılmış SQL hedefi gerekli.',1;
DECLARE @number nvarchar(20)=LEFT(CONVERT(nvarchar(36),NEWID()),16);
INSERT yys.Student(Number,FirstName,LastName,BirthDate) VALUES(@number,N'Deneme',N'Örnek','20030101');
DECLARE @student int=SCOPE_IDENTITY(),@bed int=(SELECT MIN(BedId) FROM yys.vBeds WHERE [State]=N'Boş');
IF @bed IS NULL THROW 51940,N'Boş yatak gerekli.',1;
DECLARE @audit bigint=(SELECT COUNT_BIG(*) FROM yys.AuditEvent);
-- Test kısıtı yalnız sonraki tahakkukları reddeder. Mevcut kısıtlar değiştirilmez.
DECLARE @max int=ISNULL((SELECT MAX(StayId) FROM yys.Charge),0);
DECLARE @ddl nvarchar(300)=CONCAT(N'ALTER TABLE yys.Charge WITH CHECK ADD CONSTRAINT CK_TestAdmissionStop CHECK(StayId<=',@max,N');');
EXEC sys.sp_executesql @ddl;
DECLARE @rejected bit=0;
BEGIN TRY
 EXEC yys.usp_CheckIn @student,@bed;
END TRY
BEGIN CATCH
 IF ERROR_NUMBER()=547 AND ERROR_MESSAGE() LIKE N'%CK_TestAdmissionStop%' SET @rejected=1;
END CATCH;
ALTER TABLE yys.Charge DROP CONSTRAINT CK_TestAdmissionStop;
IF @rejected<>1 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0
 THROW 51940,N'Beklenen kısıt hatası ve işlem sonu görülmedi.',1;
IF EXISTS(SELECT 1 FROM yys.Stay WHERE StudentId=@student)
 OR NOT EXISTS(SELECT 1 FROM yys.vBeds WHERE BedId=@bed AND [State]=N'Boş')
 OR (SELECT COUNT_BIG(*) FROM yys.AuditEvent)<>@audit
 THROW 51940,N'Hatalı tahakkuk kabul işlemini geri almadı.',1;
PRINT N'BUG-17 tahakkuk reddi konaklama, yerleşim ve işlem izini geri aldı.';
