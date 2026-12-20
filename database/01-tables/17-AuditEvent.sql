-- Değişiklik izi kaydını kendi anahtarıyla saklar.
CREATE TABLE yys.[AuditEvent] (
    Id int IDENTITY(1,1) NOT NULL CONSTRAINT PK_AuditEvent PRIMARY KEY,
    [AccountId] int NULL,
    [Entity] nvarchar(40) NOT NULL,
    [RecordId] int NOT NULL,
    [Action] nvarchar(40) NOT NULL,
    [OccurredAt] datetime2(3) NOT NULL
);
