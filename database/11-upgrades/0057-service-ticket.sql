CREATE TABLE yys.ServiceTicket (
 Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_ServiceTicket PRIMARY KEY,
 StayId int NOT NULL,
 AccountId int NOT NULL,
 Kind nvarchar(20) NOT NULL,
 Category nvarchar(40) NOT NULL,
 Subject nvarchar(120) NOT NULL,
 Body nvarchar(2000) NOT NULL,
 CreatedAt datetime2(3) NOT NULL,
 [Status] nvarchar(20) NOT NULL CONSTRAINT DF_ServiceTicket_Status DEFAULT N'Alındı',
 [Version] rowversion NOT NULL,
 CONSTRAINT FK_ServiceTicket_Stay FOREIGN KEY(StayId) REFERENCES yys.Stay(Id),
 CONSTRAINT FK_ServiceTicket_Account FOREIGN KEY(AccountId) REFERENCES yys.Account(Id),
 CONSTRAINT CK_ServiceTicket_Kind CHECK(Kind IN(N'Şikâyet',N'Öneri',N'Arıza Bildirimi')),
 CONSTRAINT CK_ServiceTicket_Status CHECK([Status] IN(N'Alındı',N'İşlemde',N'Çözüldü',N'Kapandı')),
 CONSTRAINT CK_ServiceTicket_Content CHECK(LEN(LTRIM(Category))>0 AND LEN(LTRIM(Subject))>0 AND LEN(LTRIM(Body))>0)
);
CREATE INDEX IX_ServiceTicket_Stay ON yys.ServiceTicket(StayId,Id DESC);
DENY SELECT ON OBJECT::yys.ServiceTicket TO YysApp;
