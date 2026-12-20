-- Binadaki oda kaydını kendi anahtarıyla saklar.
CREATE TABLE yys.[Room] (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Room PRIMARY KEY,
    [BlockId] int NOT NULL,
    [Number] nvarchar(12) NOT NULL,
    [Enabled] bit NOT NULL,
    [Version] rowversion NOT NULL
);
