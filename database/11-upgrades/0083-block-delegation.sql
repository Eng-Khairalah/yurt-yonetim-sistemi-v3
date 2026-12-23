-- Yetki, kişinin belirli bir bina atamasına aittir. Yeni atama eski izinleri devralmaz.
CREATE TABLE yys.BlockDelegation (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_BlockDelegation PRIMARY KEY,
    AssignmentId int NOT NULL,
    Capability nvarchar(20) NOT NULL,
    Granted bit NOT NULL,
    ActorAccountId int NOT NULL,
    ChangedAt datetime2(3) NOT NULL CONSTRAINT DF_BlockDelegation_ChangedAt DEFAULT yys.LocalNow(),
    CONSTRAINT FK_BlockDelegation_Assignment FOREIGN KEY(AssignmentId) REFERENCES yys.AccountAssignmentHistory(Id),
    CONSTRAINT FK_BlockDelegation_Actor FOREIGN KEY(ActorAccountId) REFERENCES yys.Account(Id),
    CONSTRAINT CK_BlockDelegation_Capability CHECK(Capability IN(N'Mali',N'Geçiş',N'Personel',N'Rapor',N'İnternet',N'Başvuru'))
);
CREATE INDEX IX_BlockDelegation_Last ON yys.BlockDelegation(AssignmentId,Capability,Id DESC) INCLUDE(Granted);
DENY SELECT,INSERT,UPDATE,DELETE ON OBJECT::yys.BlockDelegation TO YysApp;
