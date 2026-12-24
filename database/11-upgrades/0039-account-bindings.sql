-- AUTH1–3 • Mevcut hesap numaraları, kişiler, parolalar ve makbuzlar korunur.
DECLARE @lock int;
EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
IF SESSION_CONTEXT(N'AccountId') IS NOT NULL THROW 51011,N'Geçiş için ayrı bağlantı gerekli.',1;
ALTER TABLE yys.Account DROP CONSTRAINT CK_Account,UQ_Account_1,FK_Account_Staff;
ALTER TABLE yys.Account ALTER COLUMN StaffId int NULL;
ALTER TABLE yys.Account ADD
    StudentId int NULL,
    BlockId int NULL,
    CanDecideLeave bit NOT NULL CONSTRAINT DF_Account_CanDecideLeave DEFAULT(0),
    CanDecideMove bit NOT NULL CONSTRAINT DF_Account_CanDecideMove DEFAULT(0),
    [Version] rowversion NOT NULL;
GO
ALTER TABLE yys.Account WITH CHECK ADD
    CONSTRAINT FK_Account_Staff FOREIGN KEY(StaffId) REFERENCES yys.Staff(Id),
    CONSTRAINT FK_Account_Student FOREIGN KEY(StudentId) REFERENCES yys.Student(Id),
    CONSTRAINT FK_Account_Block FOREIGN KEY(BlockId) REFERENCES yys.[Block](Id);
CREATE UNIQUE INDEX UX_Account_Staff ON yys.Account(StaffId) WHERE StaffId IS NOT NULL;
CREATE UNIQUE INDEX UX_Account_Student ON yys.Account(StudentId) WHERE StudentId IS NOT NULL;
CREATE INDEX IX_Account_Block ON yys.Account(BlockId,Enabled) INCLUDE(CanDecideLeave,CanDecideMove)
    WHERE BlockId IS NOT NULL;

ALTER TABLE yys.AccountAssignmentHistory WITH CHECK ADD
    CONSTRAINT FK_AccountAssignmentHistory_Account FOREIGN KEY(AccountId) REFERENCES yys.Account(Id),
    CONSTRAINT FK_AccountAssignmentHistory_Actor FOREIGN KEY(ActorAccountId) REFERENCES yys.Account(Id),
    CONSTRAINT FK_AccountAssignmentHistory_Block FOREIGN KEY(BlockId) REFERENCES yys.[Block](Id),
    CONSTRAINT CK_AccountAssignmentHistory CHECK (
        EventType IN(N'Gözlem',N'Eski yetki kapatıldı',N'Oluşturma',N'Atama',N'Yetki',N'Askıya alma',N'Etkinleştirme',N'Parola')
        AND (([Role]=N'Bina Müdürü' AND BlockId IS NOT NULL)
          OR ([Role] IN(N'Yönetici',N'Öğrenci',N'Operasyon',N'Muhasebe')
              AND BlockId IS NULL AND CanDecideLeave=0 AND CanDecideMove=0))
    );
ALTER TABLE yys.AccountAssignmentHistory ADD CONSTRAINT UQ_AccountAssignmentHistory_Version
    UNIQUE(AccountId,AccountVersion);

-- İlk gözlem yeni sürümün kurulma anıdır. Önceki atama tarihi tahmin edilmez.
DECLARE @observed datetime2(3)=yys.LocalNow();
INSERT yys.AccountAssignmentHistory(AccountId,AccountVersion,[Role],BlockId,CanDecideLeave,CanDecideMove,Enabled,EventType,ChangedAt)
SELECT Id,[Version],[Role],BlockId,CanDecideLeave,CanDecideMove,Enabled,N'Gözlem',@observed
FROM yys.Account;

-- Yeni bir kimlik ya da bina seçme. Eski personel kaydı ve rol kodu denetim için yerinde kalır.
DECLARE @retired TABLE (Id int PRIMARY KEY);
UPDATE yys.Account SET Enabled=0 OUTPUT inserted.Id INTO @retired
WHERE [Role] IN(N'Operasyon',N'Muhasebe') AND Enabled=1;
INSERT yys.AccountAssignmentHistory(AccountId,AccountVersion,[Role],BlockId,CanDecideLeave,CanDecideMove,Enabled,EventType,ChangedAt)
SELECT a.Id,a.[Version],a.[Role],a.BlockId,a.CanDecideLeave,a.CanDecideMove,a.Enabled,N'Eski yetki kapatıldı',yys.LocalNow()
FROM yys.Account a JOIN @retired r ON r.Id=a.Id;

ALTER TABLE yys.Account WITH CHECK ADD
    CONSTRAINT CK_Account CHECK (
        LEN(LTRIM(RTRIM(Username)))>0 AND LEN(LTRIM(RTRIM(PasswordHash)))>0
        AND DATALENGTH([Role])=DATALENGTH(RTRIM([Role]))
        AND [Role] COLLATE Latin1_General_100_BIN2 IN(N'Yönetici',N'Bina Müdürü',N'Öğrenci',N'Operasyon',N'Muhasebe')
        AND ([Role] NOT IN(N'Operasyon',N'Muhasebe') OR Enabled=0)
    ),
    CONSTRAINT CK_Account_Identity CHECK (
        ([Role]=N'Öğrenci' AND StudentId IS NOT NULL AND StaffId IS NULL)
        OR ([Role]<>N'Öğrenci' AND StaffId IS NOT NULL AND StudentId IS NULL)
    ),
    CONSTRAINT CK_Account_Scope CHECK (
        ([Role]=N'Bina Müdürü' AND BlockId IS NOT NULL)
        OR ([Role]<>N'Bina Müdürü' AND BlockId IS NULL AND CanDecideLeave=0 AND CanDecideMove=0)
    );
GO
CREATE OR ALTER TRIGGER yys.tr_AccountAssignment
ON yys.Account
AFTER INSERT,UPDATE,DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN;
    DECLARE @actor int=TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')),@now datetime2(3)=yys.LocalNow();
    IF EXISTS(SELECT 1 FROM deleted d LEFT JOIN inserted i ON i.Id=d.Id WHERE i.Id IS NULL)
        THROW 51009,N'Hesap silinemez. Gerekirse erişimi askıya alın.',1;
    IF EXISTS(
        SELECT 1 FROM inserted i LEFT JOIN deleted d ON d.Id=i.Id
        WHERE (i.[Role] IN(N'Operasyon',N'Muhasebe') AND (d.Id IS NULL OR i.[Role]<>d.[Role]))
           OR (d.Id IS NOT NULL AND EXISTS (
                SELECT d.StaffId,d.StudentId,CONVERT(varbinary(100),d.Username)
                EXCEPT SELECT i.StaffId,i.StudentId,CONVERT(varbinary(100),i.Username)
           ))
    ) THROW 51009,N'Hesap kimliği değiştirilemez ve eski rol atanamaz.',1;
    IF EXISTS(
        SELECT 1 FROM inserted i JOIN deleted d ON d.Id=i.Id WHERE i.Id=@actor AND EXISTS (
            SELECT i.[Role],i.BlockId,i.CanDecideLeave,i.CanDecideMove
            EXCEPT SELECT d.[Role],d.BlockId,d.CanDecideLeave,d.CanDecideMove
        )
    ) THROW 51015,N'Kendi rolünüzü veya yetkilerinizi değiştiremezsiniz.',1;
    IF EXISTS(SELECT 1 FROM deleted WHERE [Role]=N'Yönetici' AND Enabled=1)
       AND NOT EXISTS(SELECT 1 FROM yys.Account WITH(UPDLOCK,HOLDLOCK) WHERE [Role]=N'Yönetici' AND Enabled=1)
        THROW 51009,N'Son etkin yurt müdürü korunmalıdır.',1;

    DECLARE @events TABLE(Id int PRIMARY KEY,EventType nvarchar(24));
    INSERT @events
    SELECT i.Id,
        CASE WHEN d.Id IS NULL THEN N'Oluşturma'
             WHEN i.[Role]<>d.[Role] OR ISNULL(i.BlockId,0)<>ISNULL(d.BlockId,0) THEN N'Atama'
             WHEN i.Enabled<>d.Enabled THEN IIF(i.Enabled=1,N'Etkinleştirme',N'Askıya alma')
             WHEN i.CanDecideLeave<>d.CanDecideLeave OR i.CanDecideMove<>d.CanDecideMove THEN N'Yetki'
             ELSE N'Parola' END
    FROM inserted i LEFT JOIN deleted d ON d.Id=i.Id
    WHERE d.Id IS NULL OR EXISTS (
        SELECT i.[Role],i.BlockId,i.CanDecideLeave,i.CanDecideMove,i.Enabled,CONVERT(varbinary(1024),i.PasswordHash)
        EXCEPT SELECT d.[Role],d.BlockId,d.CanDecideLeave,d.CanDecideMove,d.Enabled,CONVERT(varbinary(1024),d.PasswordHash)
    );
    INSERT yys.AccountAssignmentHistory(AccountId,AccountVersion,[Role],BlockId,CanDecideLeave,CanDecideMove,
                                        Enabled,EventType,ActorAccountId,ChangedAt)
    SELECT i.Id,i.[Version],i.[Role],i.BlockId,i.CanDecideLeave,i.CanDecideMove,i.Enabled,e.EventType,@actor,@now
    FROM inserted i JOIN @events e ON e.Id=i.Id;
    INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action],OccurredAt)
    SELECT @actor,N'Account',Id,EventType,@now FROM @events;
END;
GO
