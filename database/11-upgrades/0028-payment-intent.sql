-- H03 • Amaçlanan tutar ve işlem anahtarı istek anında sabitlenir.
-- Makbuz numarası, karar ve bakiye burada çoğaltılmaz.
CREATE TABLE yys.PaymentIntent (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_PaymentIntent PRIMARY KEY,
    AccountId int NOT NULL,
    ChargeId int NOT NULL,
    Amount decimal(12,2) NOT NULL,
    [Mode] nvarchar(16) NOT NULL,
    RequestKey uniqueidentifier NOT NULL,
    CreatedAt datetime2(3) NOT NULL,
    ExpiresAt datetime2(3) NOT NULL,
    AcknowledgedAt datetime2(3) NULL,
    CancelledAt datetime2(3) NULL
);
-- Şema düzeyindeki okuma iznini ilk geçişten itibaren kapat.
DENY SELECT ON OBJECT::yys.PaymentIntent TO YysApp;
