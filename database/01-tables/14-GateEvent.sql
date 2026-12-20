-- Fiziksel giriş veya çıkış kaydını kendi anahtarıyla saklar.
CREATE TABLE yys.[GateEvent] (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_GateEvent PRIMARY KEY,
    [StayId] int NOT NULL,
    [Direction] nvarchar(8) NOT NULL,
    [EventAt] datetime2(3) NOT NULL
);
