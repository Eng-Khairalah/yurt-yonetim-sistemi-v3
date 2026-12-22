CREATE TABLE yys.TicketReply (
 Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_TicketReply PRIMARY KEY,
 ServiceTicketId int NOT NULL,
 AccountId int NOT NULL,
 [Status] nvarchar(20) NOT NULL,
 Body nvarchar(2000) NOT NULL,
 CreatedAt datetime2(3) NOT NULL,
 CONSTRAINT FK_TicketReply_Ticket FOREIGN KEY(ServiceTicketId) REFERENCES yys.ServiceTicket(Id),
 CONSTRAINT FK_TicketReply_Account FOREIGN KEY(AccountId) REFERENCES yys.Account(Id),
 CONSTRAINT CK_TicketReply_Status CHECK([Status] IN(N'Alındı',N'İşlemde',N'Çözüldü',N'Kapandı')),
 CONSTRAINT CK_TicketReply_Body CHECK(LEN(LTRIM(Body))>0)
);
CREATE INDEX IX_TicketReply_Ticket ON yys.TicketReply(ServiceTicketId,Id);
DENY SELECT ON OBJECT::yys.TicketReply TO YysApp;
