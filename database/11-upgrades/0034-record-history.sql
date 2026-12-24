-- M05 • Durum olayları izinle aynı işlemde kaydedilir.
DECLARE @lock int;
EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;

ALTER TABLE yys.LeaveStatusHistory WITH CHECK ADD CONSTRAINT FK_LeaveStatusHistory_LeaveRequest
    FOREIGN KEY (LeaveRequestId) REFERENCES yys.LeaveRequest(Id);
ALTER TABLE yys.LeaveStatusHistory WITH CHECK ADD CONSTRAINT FK_LeaveStatusHistory_Account
    FOREIGN KEY (AccountId) REFERENCES yys.Account(Id);
ALTER TABLE yys.LeaveStatusHistory WITH CHECK ADD CONSTRAINT CK_LeaveStatusHistory CHECK (
    [Status] IN (N'Taslak',N'Bekliyor',N'Onaylandı',N'Reddedildi',N'İptal')
    AND Origin IN (N'Gözlem',N'İşlem',N'Ayrılış',N'Örnek')
    AND (Origin<>N'Ayrılış' OR [Status]=N'İptal')
    AND (Origin NOT IN (N'Gözlem',N'Örnek') OR AccountId IS NULL)
);
CREATE INDEX IX_LeaveStatusHistory_At
    ON yys.LeaveStatusHistory(LeaveRequestId,ChangedAt DESC,Id DESC) INCLUDE ([Status]);

-- Eski kararların alınma zamanı bilinmiyor. Yalnız geçiş anındaki durumu kaydet.
DECLARE @observed datetime2(3)=yys.LocalNow();
INSERT yys.LeaveStatusHistory(LeaveRequestId,[Status],ChangedAt,Origin)
SELECT Id,[Status],@observed,N'Gözlem' FROM yys.LeaveRequest WITH (TABLOCKX);
GO
CREATE OR ALTER TRIGGER yys.tr_LeaveStatusHistory
ON yys.LeaveRequest
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @now datetime2(3)=yys.LocalNow();
    INSERT yys.LeaveStatusHistory(LeaveRequestId,[Status],ChangedAt,AccountId,Origin)
    SELECT i.Id,i.[Status],@now,TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')),
           CASE WHEN i.[Status]=N'İptal' AND s.EndAt IS NOT NULL THEN N'Ayrılış' ELSE N'İşlem' END
    FROM inserted i JOIN yys.Stay s ON s.Id=i.StayId
    LEFT JOIN deleted d ON d.Id=i.Id
    WHERE d.Id IS NULL OR d.[Status]<>i.[Status];
END;
GO
-- NO ACTION ilişkisi geçmişi korur. Yalnız hiç gönderilmemiş taslak ve
-- onun taslak gözlemi silinebilir. Silme izi tr_LeaveRequest ile saklanır.
CREATE OR ALTER TRIGGER yys.tr_LeaveDraftDelete
ON yys.LeaveRequest
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS(SELECT 1 FROM deleted) RETURN;
    IF EXISTS(SELECT 1 FROM deleted WHERE [Status]<>N'Taslak')
        THROW 51009,N'Yalnızca izin taslağı silinebilir.',1;
    DELETE h FROM yys.LeaveStatusHistory h JOIN deleted d ON d.Id=h.LeaveRequestId
    WHERE h.[Status]=N'Taslak';
    DELETE l FROM yys.LeaveRequest l JOIN deleted d ON d.Id=l.Id WHERE l.[Status]=N'Taslak';
END;
GO
-- Yalnız eski kayıtlar için doğrulanamayan düzenleme anı NULL kalabilir.
ALTER TABLE yys.Charge ADD IssuedAt datetime2(3) NULL;
GO
-- Şema değişikliği kilidi geçiş işlemi bitene kadar tutulur. Özgün tr_Charge
-- tahakkuk UPDATE işlemini engeller. Yalnız geçişte kanıtlı alanı doldur.
IF NOT EXISTS(SELECT 1 FROM sys.triggers WHERE object_id=OBJECT_ID(N'yys.tr_Charge')
              AND parent_id=OBJECT_ID(N'yys.Charge') AND is_disabled=0)
    THROW 51968,N'Tahakkuk koruması etkin değil.',1;
DISABLE TRIGGER yys.tr_Charge ON yys.Charge;
;WITH Evidence AS (
    SELECT RecordId,MIN(OccurredAt) AS IssuedAt
    FROM yys.AuditEvent WHERE Entity=N'Charge' AND [Action]=N'INSERT'
    GROUP BY RecordId HAVING COUNT_BIG(*)=1
)
UPDATE c SET IssuedAt=e.IssuedAt
FROM yys.Charge c JOIN Evidence e ON e.RecordId=c.Id JOIN yys.Stay s ON s.Id=c.StayId
WHERE c.IssuedAt IS NULL AND e.IssuedAt>=s.StartAt AND e.IssuedAt<=yys.LocalNow()
  AND NOT EXISTS(SELECT 1 FROM yys.Payment p WHERE p.ChargeId=c.Id AND p.PaidAt<e.IssuedAt);
ENABLE TRIGGER yys.tr_Charge ON yys.Charge;
ALTER TABLE yys.Charge ADD CONSTRAINT DF_Charge_IssuedAt DEFAULT (yys.LocalNow()) FOR IssuedAt;
GO
CREATE OR ALTER TRIGGER yys.tr_ChargeIssuedAt
ON yys.Charge
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @now datetime2(3)=yys.LocalNow();
    IF EXISTS(
        SELECT 1 FROM inserted i JOIN yys.Stay s ON i.StayId=s.Id
        WHERE i.IssuedAt IS NULL OR i.IssuedAt>@now OR i.IssuedAt<s.StartAt
    ) THROW 51004,N'Tahakkuk düzenleme zamanı konaklama başlangıcından önce veya gelecekte olamaz.',1;
END;
GO
