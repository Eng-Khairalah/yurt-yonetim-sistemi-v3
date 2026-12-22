-- Tek hedef, tek örnek veri profili. Geçişi Migrate.ps1 kendi işlemi içinde yürütür.
DECLARE @lock int;
EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=15000;
IF @lock<0 THROW 51930,N'Örnek veri sürümü için yazma kilidi alınamadı.',1;

CREATE TABLE dbo.SeedVersion (
    Id tinyint NOT NULL CONSTRAINT PK_SeedVersion PRIMARY KEY,
    [Profile] nvarchar(12) NOT NULL,
    [Version] smallint NOT NULL,
    RecordedAt datetime2(3) NOT NULL CONSTRAINT DF_SeedVersion_RecordedAt DEFAULT SYSUTCDATETIME(),
    ProvisionedAt datetime2(3) NULL,
    CONSTRAINT CK_SeedVersion_Target CHECK (
        Id=1 AND (
            ([Profile]=N'Legacy' AND [Version]=0 AND ProvisionedAt IS NULL)
            OR ([Profile] IN (N'Small',N'Demo') AND [Version]>0)
        )
    )
);
DENY SELECT,INSERT,UPDATE,DELETE ON OBJECT::dbo.SeedVersion TO YysApp;

-- Diğer kayıtlar bu köklere zorunlu dış anahtarla bağlıdır. Geçmişi bilinmeyen
-- hedefin sürümü öğrenci numarasından veya başka bir iş alanından çıkarılamaz.
IF EXISTS(SELECT 1 FROM yys.Student WITH(HOLDLOCK))
   OR EXISTS(SELECT 1 FROM yys.Block WITH(HOLDLOCK))
   OR EXISTS(SELECT 1 FROM yys.Staff WITH(HOLDLOCK))
   OR EXISTS(SELECT 1 FROM yys.Duty WITH(HOLDLOCK))
   OR EXISTS(SELECT 1 FROM yys.FeeType WITH(HOLDLOCK))
   OR EXISTS(SELECT 1 FROM yys.AuditEvent WITH(HOLDLOCK))
    INSERT dbo.SeedVersion(Id,[Profile],[Version]) VALUES(1,N'Legacy',0);
