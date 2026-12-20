-- Personel kaydını kendi anahtarıyla saklar.
CREATE TABLE yys.[Staff] (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Staff PRIMARY KEY,
    [Code] nvarchar(20) NOT NULL,
    [Name] nvarchar(100) NOT NULL
);
