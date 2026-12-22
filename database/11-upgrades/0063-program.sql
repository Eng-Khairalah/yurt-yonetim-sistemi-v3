CREATE TABLE yys.Program (
 Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Program PRIMARY KEY,
 AccountId int NOT NULL,
 [Name] nvarchar(100) NOT NULL,
 Organizer nvarchar(100) NOT NULL,
 [Description] nvarchar(600) NOT NULL,
 Location nvarchar(120) NOT NULL,
 StartsAt datetime2(3) NOT NULL,
 OpensAt datetime2(3) NOT NULL,
 ClosesAt datetime2(3) NOT NULL,
 Capacity int NOT NULL,
 [Status] nvarchar(16) NOT NULL CONSTRAINT DF_Program_Status DEFAULT N'Taslak',
 CreatedAt datetime2(3) NOT NULL,
 [Version] rowversion NOT NULL,
 CONSTRAINT FK_Program_Account FOREIGN KEY(AccountId) REFERENCES yys.Account(Id),
 CONSTRAINT CK_Program_Fields CHECK(LEN(LTRIM([Name]))>0 AND LEN(LTRIM(Organizer))>0 AND LEN(LTRIM([Description]))>0 AND LEN(LTRIM(Location))>0),
 CONSTRAINT CK_Program_Window CHECK(OpensAt<ClosesAt AND ClosesAt<=StartsAt AND Capacity BETWEEN 1 AND 10000),
 CONSTRAINT CK_Program_Status CHECK([Status] IN(N'Taslak',N'Yayında',N'İptal',N'Arşiv'))
);
CREATE INDEX IX_Program_Window ON yys.Program([Status],StartsAt,Id);
DENY SELECT ON OBJECT::yys.Program TO YysApp;
