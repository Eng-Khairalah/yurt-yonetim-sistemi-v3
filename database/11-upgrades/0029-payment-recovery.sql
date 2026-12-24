-- H03 • Tek sonuçlanmamış istek, yetkili sorgulama ve makbuzun yeniden teslimi.
ALTER TABLE yys.PaymentIntent WITH CHECK ADD CONSTRAINT FK_PaymentIntent_Account
    FOREIGN KEY(AccountId) REFERENCES yys.Account(Id);
ALTER TABLE yys.PaymentIntent WITH CHECK ADD CONSTRAINT FK_PaymentIntent_Charge
    FOREIGN KEY(ChargeId) REFERENCES yys.Charge(Id);
ALTER TABLE yys.PaymentIntent ADD CONSTRAINT UQ_PaymentIntent_RequestKey UNIQUE(RequestKey);
ALTER TABLE yys.PaymentIntent WITH CHECK ADD CONSTRAINT CK_PaymentIntent_Terms CHECK (
    Amount>0 AND [Mode] IN(N'Personel',N'Demo')
    AND RequestKey<>'00000000-0000-0000-0000-000000000000'
    AND ExpiresAt>CreatedAt AND ExpiresAt<=DATEADD(day,1,CreatedAt)
    AND (AcknowledgedAt IS NULL OR AcknowledgedAt>=CreatedAt)
    AND (CancelledAt IS NULL OR CancelledAt>=CreatedAt)
    AND (AcknowledgedAt IS NULL OR CancelledAt IS NULL)
);
CREATE UNIQUE INDEX UX_PaymentIntent_Open ON yys.PaymentIntent(AccountId)
    WHERE AcknowledgedAt IS NULL AND CancelledAt IS NULL;
CREATE INDEX IX_PaymentIntent_Charge ON yys.PaymentIntent(ChargeId);
GO

-- Kimlik ve yetki, dıştaki yordamın aldığı yazma kilidi altında doğrulanır.
-- Öğrenci bağlantısı ve deneme hedefi doğrulanana kadar Demo kapalıdır.
CREATE OR ALTER PROCEDURE yys.usp_PaymentActor
    @Mode nvarchar(16), @Actor int OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET @Actor=TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId'));
    IF @Mode IS NULL OR @Mode<>N'Personel' OR NOT EXISTS(
        SELECT 1 FROM yys.Account WITH (HOLDLOCK)
        WHERE Id=@Actor AND Enabled=1 AND [Role] IN(N'Yönetici',N'Muhasebe')
    ) THROW 51017,N'Ödeme işlemi için yetkiniz yok.',1;
END;
GO
DENY EXECUTE ON OBJECT::yys.usp_PaymentActor TO YysApp;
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
        EXEC yys.usp_PaymentActor @Mode,@actor OUTPUT;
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
            EXEC yys.usp_PaymentActor @Mode,@actor OUTPUT;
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
