-- Bina kaydını kendi anahtarıyla saklar.
CREATE TABLE yys.[Block] (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Block PRIMARY KEY,
    [Code] nvarchar(12) NOT NULL,
    [Name] nvarchar(80) NOT NULL
);
