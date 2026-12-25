CREATE OR ALTER PROCEDURE yys.usp_BuildingHome @q nvarchar(100),@skip bigint
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @block int=(SELECT BlockId FROM yys.ActiveSession() WHERE [Role]=N'Bina Müdürü');
    IF @block IS NULL THROW 51015,N'Bina yetkisi gerekli.',1;
    SELECT b.PlacementId,b.BedId,b.Label,b.Enabled,b.[State],s.[Number],CONCAT(s.FirstName,N' ',s.LastName) AS [Name]
    INTO #LocalBeds FROM yys.vBeds b LEFT JOIN yys.Student s ON s.Id=b.StudentId
    WHERE b.BlockId=@block;
    SELECT COUNT(CASE WHEN [State]<>N'Kaldırıldı' THEN 1 END) AS Capacity,
        COUNT(CASE WHEN [State]=N'Bakımda' THEN 1 END) AS Maintenance,
        COUNT(CASE WHEN Enabled=1 THEN 1 END) AS OperationalCapacity,
        COUNT(CASE WHEN [State]=N'Dolu' THEN 1 END) AS Occupied,
        COUNT(CASE WHEN [State]=N'Boş' THEN 1 END) AS Available FROM #LocalBeds;
    SELECT PlacementId,BedId,Label,[Number],[Name] INTO #Residents FROM #LocalBeds
    WHERE [Number] IS NOT NULL AND (@q=N'' OR CHARINDEX(@q,[Number])>0 OR CHARINDEX(@q,[Name])>0 OR CHARINDEX(@q,Label)>0);
    SELECT COUNT(*) FROM #Residents;
    SELECT r.PlacementId,r.Label,r.[Number],r.[Name],CONVERT(bit,IIF(d.Id IS NULL,0,1)) AS PendingDeparture
    FROM #Residents r LEFT JOIN yys.DepartureRequest d ON d.PlacementId=r.PlacementId AND d.ClosedAt IS NULL
    ORDER BY r.[Number],r.BedId
        OFFSET @skip ROWS FETCH NEXT 20 ROWS ONLY;
END;
GO
-- Bina numarası istemciden alınmaz. Mali erişim hem güncel yerleşimi hem işlem anını denetler.
CREATE OR ALTER PROCEDURE yys.usp_BlockOperations @Capability nvarchar(20), @Page int=1
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @block int=(SELECT BlockId FROM yys.MyBlock(@Capability)),@skip bigint=(CONVERT(bigint,@Page)-1)*20;
 IF @block IS NULL OR @Capability NOT IN(N'Geçiş',N'Mali',N'Rapor') THROW 51015,N'Bina yetkisi gerekli.',1;
 IF @Page IS NULL OR @Page<1 THROW 51004,N'Sayfa geçersiz.',1;
 SELECT b.PlacementId,b.StayId,b.Label,s.Number,CONCAT(s.FirstName,N' ',s.LastName) AS StudentName
 INTO #Residents FROM yys.vBeds b JOIN yys.Student s ON s.Id=b.StudentId WHERE b.BlockId=@block;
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
 SELECT r.Number,r.StudentName,r.Label,c.Id ChargeId,f.Name AS FeeType,c.[Period],c.DueDate,c.Amount,c.StayId,COUNT(*) OVER() Total
 INTO #Bills FROM #Residents r JOIN yys.Charge c ON c.StayId=r.StayId JOIN yys.FeeType f ON f.Id=c.FeeTypeId
 WHERE EXISTS(SELECT 1 FROM yys.Placement p JOIN yys.Bed b ON b.Id=p.BedId JOIN yys.Room o ON o.Id=b.RoomId
   WHERE p.StayId=c.StayId AND o.BlockId=@block AND p.StartAt<=c.IssuedAt AND (p.EndAt IS NULL OR p.EndAt>c.IssuedAt))
 ORDER BY c.Id DESC OFFSET @skip ROWS FETCH NEXT 20 ROWS ONLY;
 SELECT Number,StudentName,Label,ChargeId,FeeType,[Period],DueDate,Amount,Total FROM #Bills ORDER BY ChargeId DESC;
 SELECT x.Id,x.ChargeId,x.PaidAt,x.Amount,CONVERT(bit,IIF(v.Id IS NULL,0,1)) AS Reversed
 FROM #Bills c JOIN yys.Payment x ON x.ChargeId=c.ChargeId LEFT JOIN yys.PaymentReversal v ON v.PaymentId=x.Id
 WHERE EXISTS(SELECT 1 FROM yys.Placement p JOIN yys.Bed b ON b.Id=p.BedId JOIN yys.Room o ON o.Id=b.RoomId
   WHERE p.StayId=c.StayId AND o.BlockId=@block AND p.StartAt<=x.PaidAt AND (p.EndAt IS NULL OR p.EndAt>x.PaidAt))
 ORDER BY x.Id DESC;
END;
GO
