-- Konaklamada yatak kullanım aralığı kaydını kendi anahtarıyla saklar.
CREATE TABLE yys.[Placement] (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Placement PRIMARY KEY,
    [StayId] int NOT NULL,
    [BedId] int NOT NULL,
    [StartAt] datetime2(3) NOT NULL,
    [EndAt] datetime2(3) NULL
);
