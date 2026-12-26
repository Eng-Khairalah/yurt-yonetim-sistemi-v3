CREATE OR ALTER PROCEDURE yys.usp_BuildingHome @q nvarchar(100),@skip bigint,@Overview bit=0,@History bit=0
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @block int=(SELECT BlockId FROM yys.ActiveSession() WHERE [Role]=N'Bina Müdürü');
    IF @block IS NULL THROW 51015,N'Bina yetkisi gerekli.',1;
    IF @Overview=1
    BEGIN
      DECLARE @now datetime2(3)=yys.LocalNow();
      DECLARE @Rooms int=(SELECT COUNT(*) FROM yys.Room WHERE BlockId=@block);
      DECLARE @Admissions int=(SELECT COUNT(*) FROM yys.Admission WHERE BlockId=@block AND ClosedAt IS NULL);
      DECLARE @Staff int=(SELECT COUNT(DISTINCT StaffId) FROM yys.StaffDuty WHERE BlockId=(SELECT BlockId FROM yys.MyBlock(N'Personel'))
         AND CancelledAt IS NULL AND AssignmentId IS NULL AND EndAt>@now);
      DECLARE @Leaves int=(SELECT COUNT(*) FROM yys.LeaveRequest l JOIN yys.vBeds v ON v.StayId=l.StayId WHERE v.BlockId=@block
         AND l.Status=N'Bekliyor' AND EXISTS(SELECT 1 FROM yys.ActiveSession() WHERE CanDecideLeave=1));
      DECLARE @Moves int=(SELECT COUNT(*) FROM yys.MoveRequest m JOIN yys.vBeds v ON v.PlacementId=m.PlacementId WHERE v.BlockId=@block
         AND m.ClosedAt IS NULL AND EXISTS(SELECT 1 FROM yys.ActiveSession() WHERE CanDecideMove=1));
      DECLARE @Tickets int=(SELECT COUNT(*) FROM yys.ServiceTicket t JOIN yys.vBeds v ON v.StayId=t.StayId AND v.BlockId=t.SharedBlockId
         WHERE v.BlockId=(SELECT BlockId FROM yys.MyBlock(N'Başvuru')) AND t.Status IN(N'Alındı',N'İşlemde'));
      DECLARE @Internet int=(SELECT COUNT(*) FROM yys.InternetAccess i JOIN yys.vBeds v ON v.StayId=i.StayId
         WHERE v.BlockId=(SELECT BlockId FROM yys.MyBlock(N'İnternet')) AND i.Status=N'Bekliyor');
      SELECT COUNT(CASE WHEN [State]<>N'Kaldırıldı' THEN 1 END) Capacity,
       COUNT(CASE WHEN [State]=N'Bakımda' THEN 1 END) Maintenance,
       COUNT(CASE WHEN [State]=N'Dolu' THEN 1 END) Occupied,
       COUNT(CASE WHEN [State]=N'Boş' THEN 1 END) Available,
       @Rooms AS Rooms,
       @Admissions AS Admissions,
       @Staff AS Staff,
       @Leaves AS Leaves,
       @Moves AS Moves,
       @Tickets AS Tickets,
       @Internet AS Internet
      FROM yys.vBeds WHERE BlockId=@block;
      SELECT TOP(3) p.StartAt,v.Label FROM yys.vBeds v JOIN yys.Placement p ON v.PlacementId=p.Id
        WHERE v.BlockId=@block ORDER BY p.StartAt DESC,p.Id DESC;
      RETURN;
    END;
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
    SELECT p.StartAt,CASE WHEN @History=0 THEN s.Phone END Phone,
      CASE WHEN @History=1 THEN (SELECT STRING_AGG(CONVERT(nvarchar(max),CONCAT(v.Label,N' · ',CONVERT(char(10),h.StartAt,104),N' – ',CONVERT(char(10),h.EndAt,104))),N' / ') WITHIN GROUP(ORDER BY h.StartAt DESC)
        FROM yys.Placement h JOIN yys.vBeds v ON v.BedId=h.BedId
        WHERE h.StayId=p.StayId AND v.BlockId=@block AND h.EndAt IS NOT NULL) END History,
      r.PlacementId,r.Label,r.[Number],r.[Name],CONVERT(bit,IIF(d.Id IS NULL,0,1)) AS PendingDeparture
    FROM #Residents r JOIN yys.Placement p ON p.Id=r.PlacementId JOIN yys.Stay t ON t.Id=p.StayId JOIN yys.Student s ON s.Id=t.StudentId LEFT JOIN yys.DepartureRequest d ON d.PlacementId=r.PlacementId AND d.ClosedAt IS NULL
    ORDER BY r.[Number],r.BedId
        OFFSET @skip ROWS FETCH NEXT 20 ROWS ONLY OPTION(MAX_GRANT_PERCENT=1);
END;
GO
