-- Personelin oturum yetkisi kaydını kendi anahtarıyla saklar.
CREATE TABLE yys.[Account] (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Account PRIMARY KEY,
    [StaffId] int NOT NULL,
    [Username] nvarchar(50) NOT NULL,
    [PasswordHash] nvarchar(512) NOT NULL,
    [Role] nvarchar(16) NOT NULL,
    [Enabled] bit NOT NULL
);
