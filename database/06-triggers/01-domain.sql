CREATE OR ALTER TRIGGER yys.tr_Room
ON yys.[Room]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;
    IF EXISTS (SELECT 1 FROM deleted d LEFT JOIN inserted i ON i.Id=d.Id WHERE i.Id IS NULL)
        THROW 51009, N'Oda silinemez.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i JOIN deleted d ON d.Id=i.Id
        JOIN yys.Bed b WITH (UPDLOCK,HOLDLOCK) ON b.RoomId=i.Id
        JOIN yys.Placement p WITH (UPDLOCK,HOLDLOCK) ON p.BedId=b.Id
        WHERE (i.Enabled=0 AND p.EndAt IS NULL) OR i.BlockId<>d.BlockId
    ) THROW 51002, N'Oda doluyken kapatılamaz, atama geçmişi varsa taşınamaz.', 1;

    INSERT yys.AuditEvent (AccountId, Entity, RecordId, [Action])
    SELECT TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')), N'Room', i.Id,
           CASE WHEN d.Id IS NULL THEN N'INSERT' ELSE N'UPDATE' END
    FROM inserted i LEFT JOIN deleted d ON d.Id=i.Id
    WHERE d.Id IS NULL OR EXISTS (SELECT i.BlockId, CONVERT(varbinary(24),i.[Number]), i.Enabled
                  EXCEPT SELECT d.BlockId, CONVERT(varbinary(24),d.[Number]), d.Enabled);
END;
GO

CREATE OR ALTER TRIGGER yys.tr_Bed
ON yys.[Bed]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;
    IF EXISTS (SELECT 1 FROM deleted d LEFT JOIN inserted i ON i.Id=d.Id WHERE i.Id IS NULL)
        THROW 51009, N'Yatak silinemez.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i JOIN deleted d ON d.Id=i.Id
        JOIN yys.Placement p WITH (UPDLOCK,HOLDLOCK) ON p.BedId=i.Id
        WHERE (i.Enabled=0 AND p.EndAt IS NULL) OR i.RoomId<>d.RoomId
    ) THROW 51002, N'Yatak doluyken kapatılamaz, atama geçmişi varsa taşınamaz.', 1;

    INSERT yys.AuditEvent (AccountId, Entity, RecordId, [Action])
    SELECT TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')), N'Bed', i.Id,
           CASE WHEN d.Id IS NULL THEN N'INSERT' ELSE N'UPDATE' END
    FROM inserted i LEFT JOIN deleted d ON d.Id=i.Id
    WHERE d.Id IS NULL OR EXISTS (SELECT i.RoomId, CONVERT(varbinary(24),i.[Code]), i.Enabled
                  EXCEPT SELECT d.RoomId, CONVERT(varbinary(24),d.[Code]), d.Enabled);
END;
GO

CREATE OR ALTER TRIGGER yys.tr_Stay
ON yys.[Stay]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;
    IF EXISTS (SELECT 1 FROM deleted d LEFT JOIN inserted i ON i.Id=d.Id WHERE i.Id IS NULL)
        THROW 51009, N'Konaklama silinemez.', 1;

    DECLARE @now datetime2(3)=yys.LocalNow();
    IF EXISTS (
        SELECT 1 FROM inserted i LEFT JOIN deleted d ON d.Id=i.Id
        WHERE i.StartAt>@now OR i.EndAt>@now
           OR i.StudentId<>d.StudentId OR i.StartAt<>d.StartAt
           OR (d.EndAt IS NOT NULL AND (i.EndAt IS NULL OR i.EndAt<>d.EndAt))
    ) THROW 51004, N'Konaklama geleceğe yazılamaz veya geriye dönük değiştirilemez.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.Stay x WITH (UPDLOCK,HOLDLOCK) ON x.StudentId=i.StudentId AND x.Id<>i.Id
        WHERE (i.EndAt IS NULL OR x.StartAt<i.EndAt) AND (x.EndAt IS NULL OR i.StartAt<x.EndAt)
    ) THROW 51007, N'Öğrencinin bu aralıkta başka bir konaklaması var.', 1;

    -- Ayrılma önce yerleştirmeyi, ardından konaklamayı kapatır.
    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.Placement p WITH (UPDLOCK,HOLDLOCK) ON p.StayId=i.Id
        WHERE i.EndAt IS NOT NULL AND (p.EndAt IS NULL OR p.EndAt>i.EndAt)
    ) THROW 51002, N'Konaklama kapanmadan önce yatak ataması sonlandırılmalıdır.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.GateEvent g WITH (UPDLOCK,HOLDLOCK) ON g.StayId=i.Id
        WHERE g.EventAt>=i.EndAt
    ) THROW 51013, N'Ayrılma son kapı hareketinden sonra olmalıdır.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.Charge c WITH (UPDLOCK,HOLDLOCK) ON c.StayId=i.Id
        WHERE c.[Period]>EOMONTH(i.EndAt)
    ) THROW 51004, N'Ayrılma ayından sonraya ait tahakkuk var.', 1;

    -- Durum değişikliğinin izini yalnız izin tetikleyicisi yazar.
    UPDATE l
    SET [Status]=N'İptal'
    FROM yys.LeaveRequest l
    JOIN inserted i ON i.Id=l.StayId
    JOIN deleted d ON d.Id=i.Id
    WHERE d.EndAt IS NULL AND i.EndAt IS NOT NULL
      AND (l.[Status] IN (N'Taslak',N'Bekliyor')
           OR (l.[Status]=N'Onaylandı' AND l.EndAt>i.EndAt));

    INSERT yys.AuditEvent (AccountId, Entity, RecordId, [Action])
    SELECT TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')), N'Stay', i.Id,
           CASE WHEN d.Id IS NULL THEN N'INSERT' ELSE N'UPDATE' END
    FROM inserted i LEFT JOIN deleted d ON d.Id=i.Id
    WHERE d.Id IS NULL OR EXISTS (SELECT i.EndAt
                  EXCEPT SELECT d.EndAt);
END;
GO

CREATE OR ALTER TRIGGER yys.tr_Placement
ON yys.[Placement]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;
    IF EXISTS (SELECT 1 FROM deleted d LEFT JOIN inserted i ON i.Id=d.Id WHERE i.Id IS NULL)
        THROW 51009, N'Yatak ataması silinemez.', 1;

    DECLARE @now datetime2(3)=yys.LocalNow();
    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.Stay s WITH (UPDLOCK,HOLDLOCK) ON s.Id=i.StayId
        LEFT JOIN deleted d ON d.Id=i.Id
        WHERE i.StartAt<s.StartAt OR i.StartAt>@now OR i.EndAt>@now
           OR (s.EndAt IS NOT NULL AND (i.EndAt IS NULL OR i.EndAt>s.EndAt))
           OR i.StartAt<>d.StartAt OR i.BedId<>d.BedId OR i.StayId<>d.StayId
           OR (d.EndAt IS NOT NULL AND (i.EndAt IS NULL OR i.EndAt<>d.EndAt))
    ) THROW 51004, N'Yatak ataması konaklamanın dışında olamaz veya sonradan değiştirilemez.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.Bed b WITH (UPDLOCK,HOLDLOCK) ON b.Id=i.BedId
        JOIN yys.Room r WITH (UPDLOCK,HOLDLOCK) ON r.Id=b.RoomId
        WHERE i.EndAt IS NULL AND (b.Enabled=0 OR r.Enabled=0)
    ) THROW 51005, N'Bu yatak veya oda hizmet dışı.', 1;

    -- Ayrı sınamalar iki farklı aday anahtarın ön eklerini kullanır.
    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.Placement x WITH (UPDLOCK,HOLDLOCK) ON x.BedId=i.BedId AND x.Id<>i.Id
        WHERE (i.EndAt IS NULL OR x.StartAt<i.EndAt) AND (x.EndAt IS NULL OR i.StartAt<x.EndAt)
    ) OR EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.Placement x WITH (UPDLOCK,HOLDLOCK) ON x.StayId=i.StayId AND x.Id<>i.Id
        WHERE (i.EndAt IS NULL OR x.StartAt<i.EndAt) AND (x.EndAt IS NULL OR i.StartAt<x.EndAt)
    ) THROW 51007, N'Bu yatakta veya konaklamada çakışan bir atama var.', 1;

    INSERT yys.AuditEvent (AccountId, Entity, RecordId, [Action])
    SELECT TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')), N'Placement', i.Id,
           CASE WHEN d.Id IS NULL THEN N'INSERT' ELSE N'UPDATE' END
    FROM inserted i LEFT JOIN deleted d ON d.Id=i.Id
    WHERE d.Id IS NULL OR EXISTS (SELECT i.EndAt
                  EXCEPT SELECT d.EndAt);
END;
GO

CREATE OR ALTER TRIGGER yys.tr_LeaveRequest
ON yys.[LeaveRequest]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    IF EXISTS (
        SELECT 1 FROM deleted d LEFT JOIN inserted i ON i.Id=d.Id
        WHERE i.Id IS NULL AND d.[Status]<>N'Taslak'
    ) THROW 51009, N'Yalnızca izin taslağı silinebilir.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.Stay s WITH (UPDLOCK,HOLDLOCK) ON s.Id=i.StayId
        LEFT JOIN deleted d ON d.Id=i.Id
        WHERE i.StartAt<s.StartAt
           OR i.[Status] COLLATE Latin1_General_100_BIN2 NOT IN
              (N'Taslak',N'Bekliyor',N'Onaylandı',N'Reddedildi',N'İptal')
           OR DATALENGTH(i.[Status])<>DATALENGTH(RTRIM(i.[Status]))
           OR (s.EndAt IS NOT NULL AND (i.[Status]<>N'İptal'
               OR (d.[Status]=N'Onaylandı' AND d.EndAt<=s.EndAt)))
           OR (d.Id IS NULL AND i.[Status]<>N'Taslak')
           OR i.StayId<>d.StayId OR i.StartAt<>d.StartAt OR i.EndAt<>d.EndAt
           OR CONVERT(varbinary(480),i.Reason)<>CONVERT(varbinary(480),d.Reason)
           OR (i.[Status]<>d.[Status] AND NOT (
                (d.[Status]=N'Taslak' AND i.[Status] IN (N'Bekliyor',N'İptal'))
             OR (d.[Status]=N'Bekliyor' AND i.[Status] IN (N'Onaylandı',N'Reddedildi',N'İptal'))
             OR (d.[Status]=N'Onaylandı' AND i.[Status]=N'İptal')
           ))
    ) THROW 51009, N'Konaklama veya izin durumu bu işleme uygun değil.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.LeaveRequest x WITH (UPDLOCK,HOLDLOCK) ON x.StayId=i.StayId AND x.Id<>i.Id
        WHERE i.[Status]=N'Onaylandı' AND x.[Status]=N'Onaylandı'
          AND i.StartAt<x.EndAt AND x.StartAt<i.EndAt
    ) THROW 51007, N'Bu tarihlerde onaylanmış bir izin var.', 1;

    INSERT yys.AuditEvent (AccountId, Entity, RecordId, [Action])
    SELECT TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')), N'LeaveRequest', COALESCE(i.Id,d.Id),
           CASE WHEN i.Id IS NULL THEN N'DELETE' WHEN d.Id IS NULL THEN N'INSERT'
                ELSE CONCAT(d.[Status],N' → ',i.[Status]) END
    FROM inserted i FULL OUTER JOIN deleted d ON d.Id=i.Id
    WHERE i.Id IS NULL OR d.Id IS NULL OR i.[Status]<>d.[Status];
END;
GO

CREATE OR ALTER TRIGGER yys.tr_GateEvent
ON yys.[GateEvent]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;
    IF EXISTS (SELECT 1 FROM deleted)
        THROW 51009, N'Kapı hareketi değiştirilemez veya silinemez.', 1;

    DECLARE @now datetime2(3)=yys.LocalNow();
    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.Stay s WITH (UPDLOCK,HOLDLOCK) ON s.Id=i.StayId
        WHERE i.EventAt<s.StartAt OR i.EventAt>=s.EndAt OR i.EventAt>@now
           OR i.Direction COLLATE Latin1_General_100_BIN2 NOT IN (N'Çıkış',N'Giriş')
           OR DATALENGTH(i.Direction)<>DATALENGTH(RTRIM(i.Direction))
    ) THROW 51013, N'Kapı hareketi konaklama içinde ve en geç şu anda olmalıdır.', 1;

    -- Toplu eklemede satırları işlem sırasına göre değil olay saatine göre karşılaştır.
    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.GateEvent x WITH (UPDLOCK,HOLDLOCK) ON x.StayId=i.StayId AND x.EventAt>i.EventAt
        WHERE NOT EXISTS (SELECT 1 FROM inserted n WHERE n.Id=x.Id)
    ) OR EXISTS (
        SELECT 1 FROM inserted i
        OUTER APPLY (
            SELECT TOP (1) x.Direction FROM yys.GateEvent x WITH (UPDLOCK,HOLDLOCK)
            WHERE x.StayId=i.StayId AND x.EventAt<i.EventAt
            ORDER BY x.EventAt DESC
        ) prev
        WHERE i.Direction=COALESCE(prev.Direction,N'Giriş')
    ) THROW 51013, N'İlk hareket çıkış olmalı. Saatler artmalı ve yönler değişmelidir.', 1;

    INSERT yys.AuditEvent (AccountId, Entity, RecordId, [Action])
    SELECT TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')), N'GateEvent', i.Id, N'INSERT'
    FROM inserted i;
END;
GO

CREATE OR ALTER TRIGGER yys.tr_StaffDuty
ON yys.[StaffDuty]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;
    IF EXISTS (SELECT 1 FROM deleted)
        THROW 51009, N'Görev ataması değiştirilemez veya silinemez.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.StaffDuty x WITH (UPDLOCK,HOLDLOCK) ON x.StaffId=i.StaffId AND x.Id<>i.Id
        WHERE i.StartAt<x.EndAt AND x.StartAt<i.EndAt
    ) THROW 51007, N'Personelin bu aralıkta başka bir görevi var.', 1;

    INSERT yys.AuditEvent (AccountId, Entity, RecordId, [Action])
    SELECT TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')), N'StaffDuty', i.Id, N'INSERT'
    FROM inserted i;
END;
GO

CREATE OR ALTER TRIGGER yys.tr_Charge
ON yys.[Charge]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;
    IF EXISTS (SELECT 1 FROM deleted)
        THROW 51009, N'Tahakkuk değiştirilemez veya silinemez.', 1;

    DECLARE @now datetime2(3)=yys.LocalNow();
    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.Stay s WITH (UPDLOCK,HOLDLOCK) ON s.Id=i.StayId
        WHERE EOMONTH(i.[Period])<CONVERT(date,s.StartAt)
           OR i.[Period]>EOMONTH(s.EndAt) OR i.[Period]>EOMONTH(@now)
    ) THROW 51004, N'Ücret dönemi konaklama ayları içinde olmalı ve gelecek ayı kapsamamalıdır.', 1;

    INSERT yys.AuditEvent (AccountId, Entity, RecordId, [Action])
    SELECT TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')), N'Charge', i.Id, N'INSERT'
    FROM inserted i;
END;
GO

CREATE OR ALTER TRIGGER yys.tr_Payment
ON yys.[Payment]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;
    IF EXISTS (SELECT 1 FROM deleted)
        THROW 51009, N'Makbuz korunur. Düzeltme için ödemeyi iptal edin.', 1;

    DECLARE @now datetime2(3)=yys.LocalNow();
    IF EXISTS (SELECT 1 FROM inserted WHERE PaidAt>@now)
        THROW 51004, N'İleri tarihli ödeme girilemez.', 1;

    -- Her tahakkuku yalnız bir kez denetle. Aynı komutun tüm makbuzları toplama dahildir.
    IF EXISTS (
        SELECT 1 FROM (SELECT DISTINCT ChargeId FROM inserted) i
        JOIN yys.Charge c WITH (UPDLOCK,HOLDLOCK) ON c.Id=i.ChargeId
        JOIN yys.Payment p WITH (UPDLOCK,HOLDLOCK) ON p.ChargeId=c.Id
        LEFT JOIN yys.PaymentReversal r WITH (UPDLOCK,HOLDLOCK) ON r.PaymentId=p.Id
        WHERE r.Id IS NULL
        GROUP BY c.Id,c.Amount
        HAVING SUM(p.Amount)>c.Amount
    ) THROW 51008, N'Ödeme kalan borcu aşamaz.', 1;

    INSERT yys.AuditEvent (AccountId, Entity, RecordId, [Action])
    SELECT TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')), N'Payment', i.Id, N'INSERT'
    FROM inserted i;
END;
GO

CREATE OR ALTER TRIGGER yys.tr_PaymentReversal
ON yys.[PaymentReversal]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;
    IF EXISTS (SELECT 1 FROM deleted)
        THROW 51009, N'Ödeme iptali değiştirilemez veya silinemez.', 1;

    DECLARE @now datetime2(3)=yys.LocalNow();
    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN yys.Payment p WITH (UPDLOCK,HOLDLOCK) ON p.Id=i.PaymentId
        WHERE i.ReversedAt<p.PaidAt OR i.ReversedAt>@now
    ) THROW 51004, N'İptal zamanı ödeme ile şu anın arasında olmalıdır.', 1;

    INSERT yys.AuditEvent (AccountId, Entity, RecordId, [Action])
    SELECT TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')), N'PaymentReversal', i.Id, N'INSERT'
    FROM inserted i;
END;
GO
