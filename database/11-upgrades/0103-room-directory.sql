CREATE OR ALTER PROCEDURE yys.usp_LocalRooms @Page int,@RoomId int=NULL,@Summary bit=0,@Q nvarchar(50)=N''
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @block int=(SELECT BlockId FROM yys.ActiveSession() WHERE [Role]=N'Bina Müdürü');
 IF @block IS NULL OR (@RoomId IS NOT NULL AND NOT EXISTS(SELECT 1 FROM yys.Room WHERE Id=@RoomId AND BlockId=@block))
   THROW 51015,N'Oda kapsamında yetki gerekli.',1;
 SELECT r.Id,r.[Number],r.Enabled,r.[Version],b.[Name] AS BlockName,COUNT(*) OVER() AS Total
 INTO #Rooms FROM yys.Room r JOIN yys.Block b ON b.Id=r.BlockId
 WHERE r.BlockId=@block AND (@RoomId IS NULL OR r.Id=@RoomId)
 AND (@Q=N'' OR CHARINDEX(@Q,r.[Number])>0)
 ORDER BY r.[Number],r.Id OFFSET (CONVERT(bigint,@Page)-1)*10 ROWS FETCH NEXT 10 ROWS ONLY;
 SELECT r.*,n.* FROM #Rooms r CROSS APPLY(
  SELECT COUNT(CASE WHEN [State]<>N'Kaldırıldı' THEN 1 END) Capacity,
  COUNT(CASE WHEN [State]=N'Dolu' THEN 1 END) Occupied,COUNT(CASE WHEN [State]=N'Boş' THEN 1 END) Available,
  COUNT(CASE WHEN [State]=N'Bakımda' THEN 1 END) Maintenance
  FROM yys.vBeds WHERE RoomId=r.Id AND BlockId=@block
 ) n ORDER BY r.[Number],r.Id;
 SELECT v.RoomId,v.Label,v.BedId,v.BedCode,v.[State],b.[Version],
 CASE WHEN @RoomId IS NOT NULL THEN v.PlacementId END PlacementId,
 CASE WHEN @RoomId IS NOT NULL AND s.Id IS NOT NULL THEN CONCAT(s.FirstName,N' ',s.LastName) END StudentName
 FROM yys.vBeds v JOIN #Rooms r ON r.Id=v.RoomId JOIN yys.Bed b ON b.Id=v.BedId
 LEFT JOIN yys.Student s ON s.Id=v.StudentId
 WHERE @Summary=0 AND v.BlockId=@block ORDER BY v.BedCode,v.BedId;
END;
GO
