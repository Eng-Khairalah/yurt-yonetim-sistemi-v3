-- Makbuzun tamamını iptal eden kayıt kaydını kendi anahtarıyla saklar.
CREATE TABLE yys.[PaymentReversal] (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_PaymentReversal PRIMARY KEY,
    [PaymentId] int NOT NULL,
    [Reason] nvarchar(240) NOT NULL,
    [ReversedAt] datetime2(3) NOT NULL
);
