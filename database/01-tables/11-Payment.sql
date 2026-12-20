-- Ödeme makbuzu kaydını kendi anahtarıyla saklar.
CREATE TABLE yys.[Payment] (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Payment PRIMARY KEY,
    [ChargeId] int NOT NULL,
    [Amount] decimal(12,2) NOT NULL,
    [RequestKey] uniqueidentifier NOT NULL,
    [PaidAt] datetime2(3) NOT NULL
);
