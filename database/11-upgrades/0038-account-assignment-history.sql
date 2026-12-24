-- AUTH3 • Hesap bağının belirli bir sürümdeki kapsamı korunur.
-- Personel ve öğrenci kimliği hesapta sabittir. Parola özeti geçmişe kopyalanmaz.
CREATE TABLE yys.AccountAssignmentHistory (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_AccountAssignmentHistory PRIMARY KEY,
    AccountId int NOT NULL,
    AccountVersion binary(8) NOT NULL,
    [Role] nvarchar(16) NOT NULL,
    BlockId int NULL,
    CanDecideLeave bit NOT NULL,
    CanDecideMove bit NOT NULL,
    Enabled bit NOT NULL,
    EventType nvarchar(24) NOT NULL,
    ActorAccountId int NULL,
    ChangedAt datetime2(3) NOT NULL
);
DENY SELECT ON OBJECT::yys.AccountAssignmentHistory TO YysApp;
