-- Demo hedefi hem SQL örnek kaydından hem de veritabanı kapsamından doğrulanır.
CREATE OR ALTER PROCEDURE yys.usp_PaymentActor
    @Mode nvarchar(16), @Actor int OUTPUT, @ChargeId int=NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Actor=NULL;
    DECLARE @student int,@role nvarchar(16);
    SELECT @Actor=Id,@student=StudentId,@role=[Role] FROM yys.ActiveSession();
    IF @Mode=N'Personel' AND @role=N'Yönetici' RETURN;
    IF @Mode=N'Demo' AND @role=N'Öğrenci'
       AND (DB_NAME() LIKE N'YYS[_]V3[_]Test[_]_%' OR DB_NAME() LIKE N'YYS[_]V3[_]Demo[_]Portals[_]_%')
       AND EXISTS(SELECT 1 FROM dbo.SeedVersion WHERE Id=1 AND [Profile] IN(N'Small',N'Demo') AND ProvisionedAt IS NOT NULL)
       AND (@ChargeId IS NULL OR EXISTS(
           SELECT 1 FROM yys.Charge c JOIN yys.Stay s ON s.Id=c.StayId
           WHERE c.Id=@ChargeId AND s.StudentId=@student
       )) RETURN;
    THROW 51017,N'Ödeme işlemi için yetkiniz yok.',1;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_PaymentIntent
    @Action nvarchar(20),
    @RequestKey uniqueidentifier=NULL,
    @ChargeId int=NULL,
    @Amount decimal(12,2)=NULL,
    @Mode nvarchar(16)=N'Personel'
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
    SET XACT_ABORT ON;
    IF @Action IS NULL OR @Action NOT IN (N'prepare',N'lookup',N'acknowledge',N'cancel')
       OR (@Action<>N'lookup' AND @RequestKey IS NULL)
       OR @RequestKey='00000000-0000-0000-0000-000000000000'
       OR (@Action=N'prepare' AND (@ChargeId IS NULL OR @Amount IS NULL))
       OR (@Action<>N'prepare' AND (@ChargeId IS NOT NULL OR @Amount IS NOT NULL))
        THROW 51004,N'Ödeme isteği eksik veya geçersiz.',1;

    DECLARE @result TABLE(
        RequestKey uniqueidentifier,ChargeId int,Amount decimal(12,2),[Mode] nvarchar(16),
        CreatedAt datetime2(3),ExpiresAt datetime2(3),AcknowledgedAt datetime2(3),
        CancelledAt datetime2(3),PaymentId int,Expired bit
    );
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @lock int,@actor int,@now datetime2(3),@payment int,@id int;
        EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
        IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
        EXEC yys.usp_PaymentActor @Mode,@actor OUTPUT,@ChargeId;
        SET @now=yys.LocalNow();

        -- Anahtarsız sorgu yalnızca oturum sahibinin henüz kapatmadığı isteği getirir.
        IF @RequestKey IS NULL
            SELECT @RequestKey=RequestKey FROM yys.PaymentIntent WITH (UPDLOCK,HOLDLOCK)
            WHERE AccountId=@actor AND [Mode]=@Mode AND AcknowledgedAt IS NULL AND CancelledAt IS NULL;
        IF @RequestKey IS NOT NULL
        BEGIN
            SELECT @id=Id FROM yys.PaymentIntent WITH (UPDLOCK,HOLDLOCK)
            WHERE AccountId=@actor AND [Mode]=@Mode AND RequestKey=@RequestKey;
            IF @id IS NULL AND (@Action<>N'prepare' OR EXISTS(
                SELECT 1 FROM yys.PaymentIntent WHERE RequestKey=@RequestKey
            )) THROW 51017,N'Ödeme isteğine erişilemiyor.',1;
            SELECT @payment=Id FROM yys.Payment WITH (UPDLOCK,HOLDLOCK) WHERE RequestKey=@RequestKey;
        END;

        IF @Action=N'prepare' AND @id IS NULL
        BEGIN
            IF @payment IS NOT NULL THROW 51012,N'İstek anahtarı daha önce kullanıldı.',1;
            -- Zaman aşımı yalnızca hiç tahsil edilmemiş bir anahtarı kapatabilir.
            UPDATE i SET CancelledAt=@now
            FROM yys.PaymentIntent i
            WHERE i.AccountId=@actor AND i.AcknowledgedAt IS NULL AND i.CancelledAt IS NULL
                AND i.ExpiresAt<=@now AND NOT EXISTS (
                    SELECT 1 FROM yys.Payment p WITH (UPDLOCK,HOLDLOCK) WHERE p.RequestKey=i.RequestKey
                );
            IF EXISTS(SELECT 1 FROM yys.PaymentIntent WHERE AccountId=@actor AND AcknowledgedAt IS NULL AND CancelledAt IS NULL)
                THROW 51016,N'Önce açık ödeme isteğinin sonucunu kontrol edin.',1;
            IF NOT EXISTS(SELECT 1 FROM yys.Charge WITH (UPDLOCK,HOLDLOCK) WHERE Id=@ChargeId)
                THROW 51001,N'Tahakkuk bulunamadı.',1;
            IF @Amount<=0 OR @Amount>(SELECT Balance FROM yys.vBalances WHERE ChargeId=@ChargeId)
                THROW 51008,N'Tutar kalan borcu aşamaz ve pozitif olmalıdır.',1;
            INSERT yys.PaymentIntent(AccountId,ChargeId,Amount,[Mode],RequestKey,CreatedAt,ExpiresAt)
            VALUES(@actor,@ChargeId,@Amount,@Mode,@RequestKey,@now,DATEADD(minute,20,@now));
            SET @id=SCOPE_IDENTITY();
        END
        ELSE IF @Action=N'prepare'
        BEGIN
            IF NOT EXISTS(SELECT 1 FROM yys.PaymentIntent WHERE Id=@id AND ChargeId=@ChargeId AND Amount=@Amount)
                THROW 51012,N'İstek anahtarı farklı ödeme için kullanıldı.',1;
            IF @payment IS NULL AND EXISTS(SELECT 1 FROM yys.PaymentIntent WHERE Id=@id AND (CancelledAt IS NOT NULL OR ExpiresAt<=@now))
                THROW 51016,N'Ödeme isteği kapalı veya süresi doldu.',1;
        END
        ELSE IF @Action=N'acknowledge'
        BEGIN
            IF @payment IS NULL THROW 51016,N'Ödeme henüz kaydedilmedi.',1;
            UPDATE yys.PaymentIntent SET AcknowledgedAt=@now WHERE Id=@id AND AcknowledgedAt IS NULL;
        END
        ELSE IF @Action=N'cancel'
        BEGIN
            IF @payment IS NOT NULL THROW 51016,N'Ödeme kaydedildi. Makbuzu kontrol edin.',1;
            UPDATE yys.PaymentIntent SET CancelledAt=@now WHERE Id=@id AND CancelledAt IS NULL;
        END;

        INSERT @result
        SELECT RequestKey,ChargeId,Amount,[Mode],CreatedAt,ExpiresAt,AcknowledgedAt,CancelledAt,@payment,
               CONVERT(bit,IIF(@payment IS NULL AND CancelledAt IS NULL AND ExpiresAt<=@now,1,0))
        FROM yys.PaymentIntent WHERE Id=@id AND AccountId=@actor AND [Mode]=@Mode;
        COMMIT;
        SELECT * FROM @result;
    END TRY
    BEGIN CATCH
        IF XACT_STATE()<>0 ROLLBACK;
        THROW;
    END CATCH
END;
GO

-- Aynı anahtarla yeniden gönderim yeni hareket yaratmaz. İlk kayıt ve makbuz
-- teslimi aynı yetki ve istek denetimlerinden geçer. Tek ödeme defteri yys.Payment.
CREATE OR ALTER PROCEDURE yys.usp_Payment
    @ChargeId int, @Amount decimal(12,2), @RequestKey uniqueidentifier, @Mode nvarchar(16)=N'Personel'
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @lock int,@actor int,@result int,@now datetime2(3),@expires datetime2(3),@cancelled datetime2(3);
        EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
        IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
        SET @now=yys.LocalNow();
        IF @ChargeId IS NULL OR @Amount IS NULL OR @RequestKey IS NULL OR @Mode IS NULL
           OR @RequestKey='00000000-0000-0000-0000-000000000000'
            THROW 51004,N'Eksik ödeme.',1;

        -- Sadece yalıtılmış ders sınamasında dbo, daha önce bir isteğe bağlanmamış
        -- bir anahtarı doğrudan kullanabilir. Uygulama her zaman hesapla çalışır.
        IF USER_NAME()<>N'dbo' OR DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]_%'
            OR SESSION_CONTEXT(N'AccountId') IS NOT NULL OR @Mode<>N'Personel'
            OR EXISTS(SELECT 1 FROM yys.PaymentIntent WHERE RequestKey=@RequestKey)
        BEGIN
            EXEC yys.usp_PaymentActor @Mode,@actor OUTPUT,@ChargeId;
            DECLARE @originalCharge int,@originalAmount decimal(12,2);
            SELECT @originalCharge=ChargeId,@originalAmount=Amount,@expires=ExpiresAt,@cancelled=CancelledAt
            FROM yys.PaymentIntent WITH (UPDLOCK,HOLDLOCK)
            WHERE RequestKey=@RequestKey AND AccountId=@actor AND [Mode]=@Mode;
            IF @originalCharge IS NULL THROW 51017,N'Ödeme isteğine erişilemiyor.',1;
            IF @originalCharge<>@ChargeId OR @originalAmount<>@Amount
                THROW 51012,N'İstek anahtarı farklı ödeme için kullanıldı.',1;
        END;

        SELECT @result=Id FROM yys.Payment WITH (UPDLOCK,HOLDLOCK) WHERE RequestKey=@RequestKey;
        IF @result IS NOT NULL
        BEGIN
            IF NOT EXISTS(SELECT 1 FROM yys.Payment WHERE Id=@result AND ChargeId=@ChargeId AND Amount=@Amount)
                THROW 51012,N'İstek anahtarı farklı ödeme için kullanıldı.',1;
        END
        ELSE
        BEGIN
            IF @cancelled IS NOT NULL OR @expires<=@now THROW 51016,N'Ödeme isteği kapalı veya süresi doldu.',1;
            IF NOT EXISTS(SELECT 1 FROM yys.Charge WITH (UPDLOCK,HOLDLOCK) WHERE Id=@ChargeId)
                THROW 51001,N'Tahakkuk bulunamadı.',1;
            IF @Amount<=0 OR @Amount>(SELECT Balance FROM yys.vBalances WHERE ChargeId=@ChargeId)
                THROW 51008,N'Tutar kalan borcu aşamaz ve pozitif olmalıdır.',1;
            INSERT yys.Payment(ChargeId,Amount,RequestKey) VALUES(@ChargeId,@Amount,@RequestKey);
            SET @result=SCOPE_IDENTITY();
        END;
        COMMIT;
        SELECT @result AS Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE()<>0 ROLLBACK;
        THROW;
    END CATCH
END;
GO
CREATE OR ALTER VIEW yys.vPaymentOrigin AS
SELECT p.Id,ISNULL(i.[Mode],N'Personel') AS PaymentMode
FROM yys.Payment p LEFT JOIN yys.PaymentIntent i ON i.RequestKey=p.RequestKey;
GO
CREATE OR ALTER PROCEDURE yys.usp_StudentLedger @Skip bigint
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @student int=(SELECT StudentId FROM yys.ActiveSession() WHERE [Role]=N'Öğrenci');
    IF @student IS NULL THROW 51015,N'Öğrenci yetkisi gerekli.',1;
    DECLARE @demo bit=0;
    IF (DB_NAME() LIKE N'YYS[_]V3[_]Test[_]_%' OR DB_NAME() LIKE N'YYS[_]V3[_]Demo[_]Portals[_]_%')
       AND EXISTS(SELECT 1 FROM dbo.SeedVersion WHERE Id=1 AND [Profile] IN(N'Small',N'Demo') AND ProvisionedAt IS NOT NULL)
        SET @demo=1;
    SELECT @demo AS Demo,COUNT(*) AS Total,ISNULL(SUM(Balance),0) AS Balance FROM yys.vBalances WHERE StudentId=@student;
    SELECT v.ChargeId,f.[Name],v.DueDate,v.Amount,v.Balance INTO #Bills
    FROM yys.vBalances v JOIN yys.FeeType f ON f.Id=v.FeeTypeId WHERE v.StudentId=@student
    ORDER BY v.DueDate DESC,v.ChargeId DESC OFFSET @Skip ROWS FETCH NEXT 20 ROWS ONLY;
    SELECT * FROM #Bills ORDER BY DueDate DESC,ChargeId DESC;
    SELECT p.Id,p.ChargeId,p.PaidAt,p.Amount,m.PaymentMode,r.ReversedAt
    FROM #Bills b JOIN yys.Payment p ON p.ChargeId=b.ChargeId JOIN yys.vPaymentOrigin m ON m.Id=p.Id
    LEFT JOIN yys.PaymentReversal r ON r.PaymentId=p.Id ORDER BY p.PaidAt DESC,p.Id DESC;
END;
GO
