-- Ücret türü kaydını kendi anahtarıyla saklar.
CREATE TABLE yys.[FeeType] (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_FeeType PRIMARY KEY,
    [Name] nvarchar(60) NOT NULL
);
