-- Görev tanımı kaydını kendi anahtarıyla saklar.
CREATE TABLE yys.[Duty] (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Duty PRIMARY KEY,
    [Name] nvarchar(80) NOT NULL
);
