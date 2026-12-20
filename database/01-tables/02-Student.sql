-- Kayıtlı öğrenci kaydını kendi anahtarıyla saklar.
CREATE TABLE yys.[Student] (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Student PRIMARY KEY,
    [Number] nvarchar(20) NOT NULL,
    [FirstName] nvarchar(60) NOT NULL,
    [LastName] nvarchar(60) NOT NULL,
    [BirthDate] date NOT NULL,
    [Phone] nvarchar(24) NULL,
    [Version] rowversion NOT NULL
);
