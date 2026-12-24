CREATE OR ALTER PROCEDURE yys.usp_BuildingHome @q nvarchar(100),@skip bigint
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @block int=(SELECT BlockId FROM yys.ActiveSession() WHERE [Role]=N'Bina Müdürü');
    IF @block IS NULL THROW 51015,N'Bina yetkisi gerekli.',1;
    SELECT b.BedId,b.Label,b.Enabled,b.[State],s.[Number],CONCAT(s.FirstName,N' ',s.LastName) AS [Name]
    INTO #LocalBeds FROM yys.vBeds b LEFT JOIN yys.Student s ON s.Id=b.StudentId
    WHERE b.BlockId=@block;
    SELECT COUNT(CASE WHEN Enabled=1 THEN 1 END) AS Capacity,
        COUNT(CASE WHEN [State]=N'Dolu' THEN 1 END) AS Occupied,
        COUNT(CASE WHEN [State]=N'Boş' THEN 1 END) AS Available FROM #LocalBeds;
    SELECT BedId,Label,[Number],[Name] INTO #Residents FROM #LocalBeds
    WHERE [Number] IS NOT NULL AND (@q=N'' OR CHARINDEX(@q,[Number])>0 OR CHARINDEX(@q,[Name])>0 OR CHARINDEX(@q,Label)>0);
    SELECT COUNT(*) FROM #Residents;
    SELECT Label,[Number],[Name] FROM #Residents ORDER BY [Number],BedId
        OFFSET @skip ROWS FETCH NEXT 20 ROWS ONLY;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_StudentHome
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @student int=(SELECT StudentId FROM yys.ActiveSession() WHERE [Role]=N'Öğrenci');
    IF @student IS NULL THROW 51015,N'Öğrenci yetkisi gerekli.',1;
    SELECT s.[Number],b.Label,t.StartAt,
        (SELECT ISNULL(SUM(Balance),0) FROM yys.vBalances WHERE StudentId=@student) AS Balance,
        (SELECT COUNT(*) FROM yys.LeaveRequest l JOIN yys.Stay st ON st.Id=l.StayId
         WHERE st.StudentId=@student AND l.[Status]=N'Bekliyor') AS Pending
    FROM yys.Student s LEFT JOIN yys.Stay t ON t.StudentId=s.Id AND t.EndAt IS NULL
    LEFT JOIN yys.vBeds b ON b.StayId=t.Id WHERE s.Id=@student;
    SELECT TOP(10) l.StartAt,l.EndAt,l.[Status] FROM yys.LeaveRequest l
    JOIN yys.Stay t ON t.Id=l.StayId WHERE t.StudentId=@student ORDER BY l.StartAt DESC,l.Id DESC;
    SELECT TOP(10) v.[Period],f.[Name],v.Amount,v.Balance,v.DueDate FROM yys.vBalances v
    JOIN yys.FeeType f ON f.Id=v.FeeTypeId WHERE v.StudentId=@student ORDER BY v.DueDate DESC,v.ChargeId DESC;
END;
GO
