CREATE TABLE yys.InternetAccess (
 Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_InternetAccess PRIMARY KEY,
 StayId int NOT NULL,
 AccountId int NOT NULL,
 TermsVersion nvarchar(16) NOT NULL,
 AcceptedAt datetime2(3) NOT NULL,
 [Status] nvarchar(20) NOT NULL CONSTRAINT DF_InternetAccess_Status DEFAULT N'Bekliyor',
 EndedAt datetime2(3) NULL,
 [Version] rowversion NOT NULL,
 CONSTRAINT FK_InternetAccess_Stay FOREIGN KEY(StayId) REFERENCES yys.Stay(Id),
 CONSTRAINT FK_InternetAccess_Account FOREIGN KEY(AccountId) REFERENCES yys.Account(Id),
 CONSTRAINT CK_InternetAccess_Terms CHECK(LEN(TermsVersion)>0),
 CONSTRAINT CK_InternetAccess_Status CHECK(
    ([Status] IN(N'Bekliyor',N'Etkin',N'Askıda') AND EndedAt IS NULL)
 OR ([Status] IN(N'Reddedildi',N'İptal',N'Sona erdi') AND EndedAt IS NOT NULL AND EndedAt>=AcceptedAt))
);
CREATE UNIQUE INDEX UX_InternetAccess_Stay ON yys.InternetAccess(StayId) WHERE EndedAt IS NULL;
DENY SELECT ON OBJECT::yys.InternetAccess TO YysApp;
