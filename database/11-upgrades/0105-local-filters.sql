-- Geçmiş kararları değiştirmeden İstanbul saatiyle işaretle.
CREATE OR ALTER PROCEDURE yys.usp_PortalLeaves @Page int,@Q nvarchar(100)=NULL,@Status nvarchar(20)=NULL,@First date=NULL,@Last date=NULL
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @student int,@block int,@actor int,@role nvarchar(16);
 SELECT @actor=Id,@student=StudentId,@block=BlockId,@role=[Role] FROM yys.ActiveSession()
 WHERE [Role]=N'Öğrenci' OR ([Role]=N'Bina Müdürü' AND CanDecideLeave=1);
 IF @actor IS NULL THROW 51015,N'İzin listesine erişilemiyor.',1;
 SELECT s.Number,l.Id,l.StartAt,l.EndAt,l.Reason,l.RejectionReason,
   CONVERT(bit,IIF(l.EndAt<=yys.LocalNow() AND l.Status IN(N'Taslak',N'Bekliyor'),1,0)) AS Expired,l.[Status],l.[Version],COUNT(*) OVER() AS Total,
   CONCAT(s.FirstName,N' ',s.LastName) AS StudentName,
   CONVERT(bit,IIF(EXISTS(SELECT 1 FROM yys.LeaveStatusHistory h WHERE h.LeaveRequestId=l.Id
       AND h.[Status]=N'Taslak' AND h.AccountId=@actor),1,0)) AS OwnDraft
 INTO #Selected FROM yys.LeaveRequest l JOIN yys.Stay t ON t.Id=l.StayId
 JOIN yys.Student s ON s.Id=t.StudentId
 WHERE ((@role=N'Öğrenci' AND t.StudentId=@student)
    OR (@role=N'Bina Müdürü' AND (l.[Status]<>N'Taslak' OR EXISTS(
       SELECT 1 FROM yys.LeaveStatusHistory h WHERE h.LeaveRequestId=l.Id AND h.[Status]=N'Taslak' AND h.AccountId=@actor))
       AND EXISTS(
       SELECT 1 FROM yys.vBeds b WHERE b.StayId=t.Id AND b.BlockId=@block)))
   AND (@Q IS NULL OR CHARINDEX(@Q,CONCAT(s.Number,N' ',s.FirstName,N' ',s.LastName))>0)
   AND (@Status IS NULL OR l.[Status]=@Status)
   AND (@First IS NULL OR l.EndAt>=@First)
   AND (@Last IS NULL OR CAST(l.StartAt AS date)<=@Last)
 ORDER BY l.Id DESC OFFSET (CONVERT(bigint,@Page)-1)*20 ROWS FETCH NEXT 20 ROWS ONLY;
 SELECT * FROM #Selected ORDER BY Id DESC;
 SELECT h.LeaveRequestId,h.[Status],h.ChangedAt FROM yys.LeaveStatusHistory h
 JOIN #Selected l ON l.Id=h.LeaveRequestId ORDER BY h.Id;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_BlockOperations @Capability nvarchar(20), @Page int=1,@Q nvarchar(100)=NULL
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @block int=(SELECT BlockId FROM yys.MyBlock(@Capability)),@skip bigint=(CONVERT(bigint,@Page)-1)*20;
 IF @block IS NULL OR @Capability NOT IN(N'Geçiş',N'Mali',N'Rapor') THROW 51015,N'Bina yetkisi gerekli.',1;
 IF @Page IS NULL OR @Page<1 THROW 51004,N'Sayfa geçersiz.',1;
 SELECT b.PlacementId,b.StayId,b.Label,s.Number,CONCAT(s.FirstName,N' ',s.LastName) AS StudentName
 INTO #Residents FROM yys.vBeds b JOIN yys.Student s ON s.Id=b.StudentId WHERE b.BlockId=@block
 AND (@Q IS NULL OR CHARINDEX(@Q,CONCAT(s.Number,N' ',s.FirstName,N' ',s.LastName,N' ',b.Label))>0);
 IF @Capability=N'Geçiş'
 BEGIN
    SELECT r.PlacementId,r.Label,r.Number,r.StudentName,g.Direction,CASE WHEN g.EventAt>=p.StartAt THEN g.EventAt END AS EventAt,COUNT(*) OVER() Total
    FROM #Residents r JOIN yys.Placement p ON p.Id=r.PlacementId OUTER APPLY (SELECT TOP(1) Direction,EventAt FROM yys.GateEvent
      WHERE StayId=r.StayId ORDER BY EventAt DESC,Id DESC) g
    ORDER BY r.Number OFFSET @skip ROWS FETCH NEXT 20 ROWS ONLY;
    RETURN;
 END;
 IF @Capability=N'Rapor'
 BEGIN
    SELECT COUNT(CASE WHEN [State]<>N'Kaldırıldı' THEN 1 END) AS Capacity,
        COUNT(CASE WHEN [State]=N'Bakımda' THEN 1 END) AS Maintenance,
        COUNT(CASE WHEN Enabled=1 THEN 1 END) AS OperationalCapacity,COUNT(CASE WHEN [State]=N'Dolu' THEN 1 END) Occupied,
      COUNT(CASE WHEN [State]=N'Boş' THEN 1 END) Available FROM yys.vBeds WHERE BlockId=@block;
    SELECT Label,Number,StudentName,COUNT(*) OVER() Total FROM #Residents
    ORDER BY Number OFFSET @skip ROWS FETCH NEXT 20 ROWS ONLY;
    SELECT f.Name AS StaffName,d.Name AS DutyName,a.StartAt,a.EndAt,COUNT(*) OVER() Total
    FROM yys.StaffDuty a JOIN yys.Staff f ON f.Id=a.StaffId JOIN yys.Duty d ON d.Id=a.DutyId
    WHERE a.BlockId=@block AND a.CancelledAt IS NULL ORDER BY a.StartAt DESC,a.Id DESC
    OFFSET @skip ROWS FETCH NEXT 20 ROWS ONLY;
    RETURN;
 END;
 SELECT r.Number,r.StudentName,r.Label,c.Id ChargeId,f.Name AS FeeType,c.[Period],c.DueDate,c.Amount,c.StayId,c.Amount-ISNULL((SELECT SUM(x.Amount) FROM yys.Payment x
 WHERE x.ChargeId=c.Id AND NOT EXISTS(SELECT 1 FROM yys.PaymentReversal v WHERE v.PaymentId=x.Id)),0) Balance,COUNT(*) OVER() Total
 INTO #Bills FROM #Residents r JOIN yys.Charge c ON c.StayId=r.StayId JOIN yys.FeeType f ON f.Id=c.FeeTypeId
 WHERE EXISTS(SELECT 1 FROM yys.Placement p JOIN yys.Bed b ON b.Id=p.BedId JOIN yys.Room o ON o.Id=b.RoomId
   WHERE p.StayId=c.StayId AND o.BlockId=@block AND p.StartAt<=c.IssuedAt AND (p.EndAt IS NULL OR p.EndAt>c.IssuedAt))
 ORDER BY c.Id DESC OFFSET @skip ROWS FETCH NEXT 20 ROWS ONLY;
 SELECT Number,StudentName,Label,ChargeId,FeeType,[Period],DueDate,Amount,Balance,Total FROM #Bills ORDER BY ChargeId DESC;
 SELECT x.Id,x.ChargeId,x.PaidAt,x.Amount,CONVERT(bit,IIF(v.Id IS NULL,0,1)) AS Reversed
 FROM #Bills c JOIN yys.Payment x ON x.ChargeId=c.ChargeId LEFT JOIN yys.PaymentReversal v ON v.PaymentId=x.Id
 WHERE EXISTS(SELECT 1 FROM yys.Placement p JOIN yys.Bed b ON b.Id=p.BedId JOIN yys.Room o ON o.Id=b.RoomId
   WHERE p.StayId=c.StayId AND o.BlockId=@block AND p.StartAt<=x.PaidAt AND (p.EndAt IS NULL OR p.EndAt>x.PaidAt))
 ORDER BY x.Id DESC;
END;
GO
