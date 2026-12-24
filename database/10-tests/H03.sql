-- H03 • Bağımsız test bağlantısında çalıştırılır. Yalnız yeni kurgu kayıtlarına yazar.
IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]_%' OR NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE [class]=0 AND [name]=N'YYS.Project'
      AND CONVERT(nvarchar(128),[value])=N'yurt-v3:67ac3c4d:'+DB_NAME()
) THROW 51963,N'Yalnız yalıtılmış proje sınamasında çalışır.',1;
IF @@TRANCOUNT<>0 OR (@@OPTIONS & 2)<>0 OR SESSION_CONTEXT(N'AccountId') IS NOT NULL
    THROW 51963,N'Örtük işlemleri kapatıp yeni bağlantı açın.',2;
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @tag nvarchar(12)=N'H3'+LEFT(REPLACE(CONVERT(nvarchar(36),NEWID()),N'-',N''),10);
DECLARE @now datetime2(3)=yys.LocalNow(),@actor int,@other int;
DECLARE @scopeVersion binary(8);
DECLARE @month date=DATEFROMPARTS(YEAR(@now),MONTH(@now),1);
DECLARE @first uniqueidentifier=NEWID(),@second uniqueidentifier=NEWID(),@last uniqueidentifier=NEWID();
DECLARE @drop uniqueidentifier=NEWID(),@timeout uniqueidentifier=NEWID();
INSERT yys.Staff(Code,Name) VALUES(@tag,N'Birinci Deneme'),(@tag+N'B',N'İkinci Deneme');
INSERT yys.Account(StaffId,Username,PasswordHash,[Role])
SELECT Id,Code,CONVERT(nvarchar(36),NEWID()),N'Yönetici' FROM yys.Staff WHERE Code IN(@tag,@tag+N'B');
SELECT @actor=Id FROM yys.Account WHERE Username=@tag;
SELECT @other=Id FROM yys.Account WHERE Username=@tag+N'B';
INSERT yys.Student([Number],FirstName,LastName,BirthDate) VALUES(@tag,N'Örnek',N'Öğrenci','20040430');
DECLARE @student int=SCOPE_IDENTITY();
INSERT yys.Stay(StudentId,StartAt) VALUES(@student,@now);
DECLARE @stay int=SCOPE_IDENTITY();
INSERT yys.FeeType(Name) VALUES(@tag);
DECLARE @fee int=SCOPE_IDENTITY();
INSERT yys.Charge(StayId,FeeTypeId,[Period],DueDate,Amount) VALUES(@stay,@fee,@month,EOMONTH(@month),1000);
DECLARE @charge int=SCOPE_IDENTITY();

-- Yalnız uygulama bağlamında, oturum sahibine ait hazırlanan istek kullanılabilir.
EXECUTE AS USER=N'YysApp';
IF HAS_PERMS_BY_NAME(N'yys.PaymentIntent',N'OBJECT',N'SELECT')=1
   OR HAS_PERMS_BY_NAME(N'yys.PaymentIntent',N'OBJECT',N'INSERT')=1
   OR HAS_PERMS_BY_NAME(N'yys.PaymentIntent',N'OBJECT',N'UPDATE')=1
   OR HAS_PERMS_BY_NAME(N'yys.PaymentIntent',N'OBJECT',N'DELETE')=1
   OR HAS_PERMS_BY_NAME(N'yys.usp_PaymentActor',N'OBJECT',N'EXECUTE')=1
    THROW 51963,N'Yardımcı nesne doğrudan erişilebilir.',3;
BEGIN TRY
    EXEC yys.usp_PaymentIntent N'lookup';
    THROW 51963,N'Hesapsız erişim kabul edildi.',4;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51017 OR @@TRANCOUNT<>0 THROW;
END CATCH;
REVERT;
EXEC sys.sp_set_session_context @key=N'AccountId',@value=@actor;
SET @scopeVersion=(SELECT [Version] FROM yys.Account WHERE Id=@actor);
EXEC sys.sp_set_session_context @key=N'AccountVersion',@value=@scopeVersion;
EXECUTE AS USER=N'YysApp';
BEGIN TRY
    EXEC yys.usp_Payment @charge,300,@first;
    THROW 51963,N'Hazırlanmamış ödeme kabul edildi.',5;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51017 OR @@TRANCOUNT<>0 THROW;
END CATCH;
BEGIN TRY
    EXEC yys.usp_PaymentIntent N'prepare',@first,@charge,300,N'Demo';
    THROW 51963,N'Personel deneme ödemesi açtı.',6;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51017 OR @@TRANCOUNT<>0 THROW;
END CATCH;
BEGIN TRY
    EXEC yys.usp_PaymentIntent N'prepare',@first,@charge,1000.01;
    THROW 51963,N'Borcu aşan istek kabul edildi.',7;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51008 OR @@TRANCOUNT<>0 THROW;
END CATCH;

-- Ödeme öncesi kesinti. İstek geri alınabilir. İptalden sonra geciken gönderim reddedilir.
EXEC yys.usp_PaymentIntent N'prepare',@drop,@charge,300;
EXEC yys.usp_PaymentIntent N'lookup';
BEGIN TRY
    EXEC yys.usp_PaymentIntent N'acknowledge',@drop;
    THROW 51963,N'Makbuz olmadan sonuç onaylandı.',8;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51016 OR @@TRANCOUNT<>0 THROW;
END CATCH;
EXEC yys.usp_PaymentIntent N'cancel',@drop;
BEGIN TRY
    EXEC yys.usp_Payment @charge,300,@drop;
    THROW 51963,N'İptal edilmiş istek tahsil edildi.',9;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51016 OR @@TRANCOUNT<>0 THROW;
END CATCH;
EXEC yys.usp_PaymentIntent N'prepare',@timeout,@charge,300;
REVERT;
-- Sadece bu sınamanın hazırladığı isteklerde saatin geçişini canlandır.
UPDATE yys.PaymentIntent SET CreatedAt=DATEADD(minute,-21,CreatedAt),ExpiresAt=DATEADD(minute,-21,ExpiresAt)
WHERE RequestKey=@timeout;
EXECUTE AS USER=N'YysApp';
EXEC yys.usp_PaymentIntent N'lookup',@timeout;
BEGIN TRY
    EXEC yys.usp_Payment @charge,300,@timeout;
    THROW 51963,N'Süresi dolan istek tahsil edildi.',10;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51016 OR @@TRANCOUNT<>0 THROW;
END CATCH;
EXEC yys.usp_PaymentIntent N'prepare',@first,@charge,300;
EXEC yys.usp_PaymentIntent N'prepare',@first,@charge,300;
BEGIN TRY
    EXEC yys.usp_PaymentIntent N'prepare',@second,@charge,300;
    THROW 51963,N'İkinci sekme aynı hesaba yeni istek açtı.',11;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51016 OR @@TRANCOUNT<>0 THROW;
END CATCH;
BEGIN TRY
    EXEC yys.usp_PaymentIntent N'prepare',@first,@charge,301;
    THROW 51963,N'Aynı anahtarla farklı tutar hazırlandı.',12;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51012 OR @@TRANCOUNT<>0 THROW;
END CATCH;
REVERT;
IF EXISTS(SELECT 1 FROM yys.Payment WHERE ChargeId=@charge)
   OR (SELECT COUNT(*) FROM yys.PaymentIntent WHERE AccountId=@actor AND CancelledAt IS NOT NULL)<>2
   OR (SELECT COUNT(*) FROM yys.PaymentIntent WHERE AccountId=@actor AND CancelledAt IS NULL)<>1
    THROW 51963,N'Hazırlık sırasında makbuz veya hatalı istek oluştu.',13;

-- Sunucu tahsilatı işledi ancak yanıt kullanıcıya ulaşmadı.
EXECUTE AS USER=N'YysApp';
EXEC yys.usp_Payment @charge,300,@first;
REVERT;
DECLARE @receipt int=(SELECT Id FROM yys.Payment WHERE RequestKey=@first);
IF @receipt IS NULL THROW 51963,N'Makbuz bulunamadı.',14;
UPDATE yys.PaymentIntent SET CreatedAt=DATEADD(minute,-21,CreatedAt),ExpiresAt=DATEADD(minute,-21,ExpiresAt)
WHERE RequestKey=@first;
EXEC sys.sp_set_session_context @key=N'AccountId',@value=@other;
SET @scopeVersion=(SELECT [Version] FROM yys.Account WHERE Id=@other);
EXEC sys.sp_set_session_context @key=N'AccountVersion',@value=@scopeVersion;
EXECUTE AS USER=N'YysApp';
EXEC yys.usp_PaymentIntent N'lookup';
BEGIN TRY
    EXEC yys.usp_PaymentIntent N'lookup',@first;
    THROW 51963,N'Başka hesap ödeme isteğini okudu.',15;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51017 OR @@TRANCOUNT<>0 THROW;
END CATCH;
BEGIN TRY
    EXEC yys.usp_Payment @charge,300,@first;
    THROW 51963,N'Başka hesap makbuzu teslim aldı.',16;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51017 OR @@TRANCOUNT<>0 THROW;
END CATCH;
REVERT;
EXEC sys.sp_set_session_context @key=N'AccountId',@value=@actor;
SET @scopeVersion=(SELECT [Version] FROM yys.Account WHERE Id=@actor);
EXEC sys.sp_set_session_context @key=N'AccountVersion',@value=@scopeVersion;
EXECUTE AS USER=N'YysApp';
EXEC yys.usp_PaymentIntent N'lookup';
BEGIN TRY
    EXEC yys.usp_PaymentIntent N'prepare',@second,@charge,300;
    THROW 51963,N'Makbuz görülmeden sonraki taksit kabul edildi.',17;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51016 OR @@TRANCOUNT<>0 THROW;
END CATCH;
BEGIN TRY
    EXEC yys.usp_PaymentIntent N'cancel',@first;
    THROW 51963,N'Tahsil edilmiş istek kapatıldı.',18;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51016 OR @@TRANCOUNT<>0 THROW;
END CATCH;
BEGIN TRY
    EXEC yys.usp_Payment @charge,301,@first;
    THROW 51963,N'Farklı ödeme tutarıyla eski makbuz teslim edildi.',19;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51012 OR @@TRANCOUNT<>0 THROW;
END CATCH;
EXEC yys.usp_Payment @charge,300,@first;
EXEC yys.usp_PaymentIntent N'acknowledge',@first;
EXEC yys.usp_PaymentIntent N'lookup',@first;
REVERT;
IF (SELECT COUNT(*) FROM yys.Payment WHERE ChargeId=@charge)<>1
   OR NOT EXISTS(SELECT 1 FROM yys.Payment WHERE RequestKey=@first AND Id=@receipt)
   OR NOT EXISTS(SELECT 1 FROM yys.PaymentIntent WHERE RequestKey=@first AND AcknowledgedAt IS NOT NULL)
   OR NOT EXISTS(SELECT 1 FROM yys.vBalances WHERE ChargeId=@charge AND Paid=300 AND Balance=700)
   OR (SELECT COUNT(*) FROM yys.AuditEvent WHERE Entity=N'Payment' AND RecordId=@receipt AND AccountId=@actor)<>1
    THROW 51963,N'İlk tahsilat ile makbuz veya işlem izi uyuşmuyor.',20;
PRINT N'H03 • Tek makbuz, tek ödeme izi, 700 TL bakiye.';

-- Bilinçli yeni taksit ve borç kapandıktan sonra ilk anahtarla eski makbuz.
EXECUTE AS USER=N'YysApp';
EXEC yys.usp_PaymentIntent N'prepare',@second,@charge,300;
EXEC yys.usp_Payment @charge,300,@second;
EXEC yys.usp_PaymentIntent N'acknowledge',@second;
EXEC yys.usp_PaymentIntent N'prepare',@last,@charge,400;
EXEC yys.usp_Payment @charge,400,@last;
EXEC yys.usp_PaymentIntent N'acknowledge',@last;
EXEC yys.usp_PaymentIntent N'prepare',@first,@charge,300;
EXEC yys.usp_Payment @charge,300,@first;
EXEC yys.usp_Payment @charge,400,@last;
EXEC yys.usp_PaymentIntent N'lookup';
REVERT;
-- Veri okuyan ifadenin örtük işlem durumunu ölçmemek için önce bağımsız sorgula.
DECLARE @transactions int=@@TRANCOUNT, @state int=XACT_STATE();
IF (SELECT COUNT(*) FROM yys.Payment WHERE ChargeId=@charge)<>3
   OR NOT EXISTS(SELECT 1 FROM yys.vBalances WHERE ChargeId=@charge AND Paid=1000 AND Balance=0)
   OR EXISTS(SELECT 1 FROM yys.PaymentIntent WHERE AccountId=@actor AND CancelledAt IS NULL AND AcknowledgedAt IS NULL)
   OR (SELECT COUNT(*) FROM yys.AuditEvent e JOIN yys.Payment p ON e.RecordId=p.Id
       WHERE e.Entity=N'Payment' AND p.ChargeId=@charge)<>3
   OR @transactions<>0 OR @state<>0
    THROW 51963,N'Eşit taksitler, kapanan bakiye veya makbuzlar hatalı.',21;
EXEC sys.sp_set_session_context @key=N'AccountId',@value=NULL;
SET @scopeVersion=NULL;
EXEC sys.sp_set_session_context @key=N'AccountVersion',@value=@scopeVersion;
UPDATE yys.Account SET Enabled=0 WHERE Id IN (@actor,@other);
PRINT N'H03 • 300 + 300 + 400 TL, üç makbuz, sıfır bakiye. Açık işlem yok.';
