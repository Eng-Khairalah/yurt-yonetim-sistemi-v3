CREATE TABLE yys.InternetEvent (
 Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_InternetEvent PRIMARY KEY,
 InternetAccessId int NOT NULL,
 AccountId int NOT NULL,
 [Status] nvarchar(20) NOT NULL,
 Reason nvarchar(400) NOT NULL,
 EventAt datetime2(3) NOT NULL,
 CONSTRAINT FK_InternetEvent_Access FOREIGN KEY(InternetAccessId) REFERENCES yys.InternetAccess(Id),
 CONSTRAINT FK_InternetEvent_Account FOREIGN KEY(AccountId) REFERENCES yys.Account(Id),
 CONSTRAINT CK_InternetEvent_Status CHECK([Status] IN(N'Bekliyor',N'Etkin',N'Askıda',N'Reddedildi',N'İptal',N'Sona erdi')),
 CONSTRAINT CK_InternetEvent_Reason CHECK(LEN(LTRIM(Reason))>0)
);
CREATE INDEX IX_InternetEvent_Access ON yys.InternetEvent(InternetAccessId,Id);
DENY SELECT ON OBJECT::yys.InternetEvent TO YysApp;
