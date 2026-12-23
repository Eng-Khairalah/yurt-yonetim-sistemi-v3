-- Eski izinlere dokunulmaz. Yeni taslak, gönderim ve onay güncel kurala tabidir.
CREATE OR ALTER TRIGGER yys.tr_LeavePolicy ON yys.LeaveRequest AFTER INSERT, UPDATE
AS
BEGIN
 SET NOCOUNT ON;
 SELECT i.Id,i.StayId,i.StartAt,i.EndAt INTO #CheckLeave
 FROM inserted i LEFT JOIN deleted d ON d.Id=i.Id
 WHERE (d.Id IS NULL AND i.Status=N'Taslak')
    OR (d.Status=N'Taslak' AND i.Status=N'Bekliyor')
    OR (d.Status=N'Bekliyor' AND i.Status=N'Onaylandı');
 IF @@ROWCOUNT=0 RETURN;
 DECLARE @days int=(SELECT MaxLeaveDays FROM yys.ResidencePolicy WITH(HOLDLOCK) WHERE Id=1);
 IF @days IS NULL OR EXISTS(SELECT 1 FROM #CheckLeave WHERE DATEDIFF_BIG(millisecond,StartAt,EndAt)>CONVERT(bigint,@days)*86400000)
    THROW 51027,N'İzin süresi yurt sınırını aşıyor.',1;
 IF EXISTS(SELECT 1 FROM #CheckLeave i JOIN yys.LeaveRequest x WITH(UPDLOCK,HOLDLOCK)
    ON x.StayId=i.StayId AND x.Id<>i.Id AND x.Status IN(N'Taslak',N'Bekliyor',N'Onaylandı')
    WHERE i.StartAt<x.EndAt AND x.StartAt<i.EndAt)
    THROW 51028,N'Tarihler başka bir izinle çakışıyor.',1;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_LeavePolicy
AS
BEGIN
 SET NOCOUNT ON;
 IF NOT EXISTS(SELECT 1 FROM yys.ActiveSession()) THROW 51015,N'Oturum gerekli.',1;
 SELECT CONVERT(int,MaxLeaveDays) MaxLeaveDays,CONVERT(char(10),yys.LocalNow(),23) Today
 FROM yys.ResidencePolicy WHERE Id=1;
END;
GO
