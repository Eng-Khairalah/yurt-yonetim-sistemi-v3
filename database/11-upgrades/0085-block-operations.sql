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
    SELECT r.PlacementId,r.Label,r.Number,r.StudentName,g.Direction,g.EventAt,COUNT(*) OVER() Total
    FROM #Residents r OUTER APPLY (SELECT TOP(1) Direction,EventAt FROM yys.GateEvent
      WHERE StayId=r.StayId ORDER BY EventAt DESC,Id DESC) g
    ORDER BY r.Number OFFSET @skip ROWS FETCH NEXT 20 ROWS ONLY;
    RETURN;
 END;
 IF @Capability=N'Rapor'
 BEGIN
    SELECT COUNT(CASE WHEN Enabled=1 THEN 1 END) AS Capacity,COUNT(CASE WHEN [State]=N'Dolu' THEN 1 END) Occupied,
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
CREATE OR ALTER PROCEDURE yys.usp_BlockGate @PlacementId int,@Direction nvarchar(8)
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@stay int;
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SELECT @stay=b.StayId FROM yys.MyBlock(N'Geçiş') a JOIN yys.vBeds b ON b.BlockId=a.BlockId WHERE b.PlacementId=@PlacementId;
  IF @stay IS NULL THROW 51015,N'Bina ve yerleşim yetkisini kontrol edin.',1;
  IF @Direction IS NULL OR @Direction NOT IN(N'Giriş',N'Çıkış') THROW 51004,N'Geçiş yönü geçersiz.',1;
  IF COALESCE((SELECT TOP(1) Direction FROM yys.GateEvent WHERE StayId=@stay ORDER BY EventAt DESC,Id DESC),N'Giriş')=@Direction
    THROW 51013,N'Aynı yönde iki geçiş yapılamaz.',1;
  INSERT yys.GateEvent(StayId,Direction,EventAt) VALUES(@stay,@Direction,yys.LocalNow());
  DECLARE @id int=SCOPE_IDENTITY();
  COMMIT;
  SELECT @id AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
