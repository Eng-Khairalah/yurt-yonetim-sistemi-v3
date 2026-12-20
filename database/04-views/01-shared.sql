CREATE OR ALTER FUNCTION yys.LocalNow() RETURNS datetime2(3) AS
BEGIN
 RETURN CONVERT(datetime2(3),SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');
END;
GO
CREATE OR ALTER VIEW yys.vBeds AS
SELECT b.Id BedId,r.Id RoomId,k.Id BlockId,k.Code BlockCode,r.[Number] RoomNumber,b.Code BedCode,
 CONCAT(k.Code,r.[Number],'-',b.Code) Label,
 CONVERT(bit,CASE WHEN b.Enabled=1 AND r.Enabled=1 THEN 1 ELSE 0 END) Enabled,
 CASE WHEN b.Enabled=0 OR r.Enabled=0 THEN N'Bakımda' WHEN p.Id IS NULL THEN N'Boş' ELSE N'Dolu' END [State],
 p.Id PlacementId,p.StayId,s.StudentId
FROM yys.Bed b JOIN yys.Room r ON r.Id=b.RoomId JOIN yys.Block k ON k.Id=r.BlockId
LEFT JOIN yys.Placement p ON p.BedId=b.Id AND p.EndAt IS NULL
LEFT JOIN yys.Stay s ON s.Id=p.StayId;
GO
CREATE OR ALTER VIEW yys.vBalances AS
WITH net AS (
 SELECT p.ChargeId,CONVERT(decimal(12,2),SUM(p.Amount)) Paid
 FROM yys.Payment p LEFT JOIN yys.PaymentReversal r ON r.PaymentId=p.Id
 WHERE r.Id IS NULL GROUP BY p.ChargeId
)
SELECT c.Id ChargeId,c.StayId,s.StudentId,c.FeeTypeId,c.[Period],c.DueDate,c.Amount,
 ISNULL(n.Paid,0) Paid,c.Amount-ISNULL(n.Paid,0) Balance
FROM yys.Charge c JOIN yys.Stay s ON s.Id=c.StayId LEFT JOIN net n ON n.ChargeId=c.Id;
