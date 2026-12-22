-- Küçük küme. Referans 15 Ekim 2026 saat 12.00. Yalnız boş proje veritabanına yüklenir.
SET XACT_ABORT ON;
IF NOT EXISTS(SELECT 1 FROM sys.extended_properties WHERE class=0 AND name=N'YYS.Project' AND CONVERT(nvarchar(128),value)=N'yurt-v3:67ac3c4d:'+DB_NAME()) THROW 51900,N'Yanlış veritabanı.',1;
IF @@TRANCOUNT<>1 OR ISNULL(APPLOCK_MODE(N'public',N'yys:write',N'Transaction'),N'NoLock')<>N'Exclusive'
   OR EXISTS(SELECT 1 FROM dbo.SeedVersion)
    THROW 51930,N'Örnek veriyi yalnızca kurulum betiğiyle yükleyin.',1;
INSERT yys.Block(Code,Name) VALUES('A',N'Akdeniz'),('B',N'Boğaziçi');
DECLARE @a int=(SELECT Id FROM yys.Block WHERE Code='A'),@b int=(SELECT Id FROM yys.Block WHERE Code='B');
INSERT yys.Room(BlockId,[Number]) VALUES(@a,'101'),(@b,'204'),(@b,'205');
INSERT yys.Bed(RoomId,Code,Enabled) SELECT Id,'01',1 FROM yys.Room;
INSERT yys.Bed(RoomId,Code,Enabled) SELECT Id,'02',IIF([Number]='101',1,0) FROM yys.Room WHERE [Number]<>'205';
INSERT yys.Student([Number],FirstName,LastName,BirthDate) VALUES
('1042',N'İpek',N'Şahin','20050114'),('1043',N'Çağrı',N'Öztürk','20040327'),
('1044',N'Öykü',N'Yılmaz','20050718'),('1045',N'Şule',N'Işık','20060322');
INSERT yys.Stay(StudentId,StartAt,EndAt)
SELECT Id,'2026-09-01T10:00:00',CASE WHEN [Number]='1044' THEN '2026-09-30T10:00:00' END FROM yys.Student WHERE [Number]<>'1045';
DECLARE @x int=(SELECT s.Id FROM yys.Stay s JOIN yys.Student u ON u.Id=s.StudentId WHERE u.[Number]='1042'),
 @y int=(SELECT s.Id FROM yys.Stay s JOIN yys.Student u ON u.Id=s.StudentId WHERE u.[Number]='1043'),
 @z int=(SELECT s.Id FROM yys.Stay s JOIN yys.Student u ON u.Id=s.StudentId WHERE u.[Number]='1044');
INSERT yys.Placement(StayId,BedId,StartAt,EndAt)
SELECT v.stay,b.BedId,v.t1,v.t2 FROM (VALUES
 (@x,N'A',N'101',N'02','2026-09-01T10:00:00',NULL),(@y,N'B',N'204',N'01','2026-09-01T10:00:00','2026-09-15T10:00:00'),
 (@y,N'A',N'101',N'01','2026-09-15T10:00:00',NULL),(@z,N'B',N'205',N'01','2026-09-01T10:00:00','2026-09-30T10:00:00')) v(stay,blockCode,roomNumber,bedCode,t1,t2)
 JOIN yys.vBeds b ON b.BlockCode=v.blockCode AND b.RoomNumber=v.roomNumber AND b.BedCode=v.bedCode;
INSERT yys.FeeType(Name) VALUES(N'Yurt'),(N'Depozito');
DECLARE @f int=(SELECT Id FROM yys.FeeType WHERE Name=N'Yurt');
INSERT yys.Charge(StayId,FeeTypeId,[Period],DueDate,Amount,IssuedAt) VALUES
 (@x,@f,'20260901','20260905',1000,'2026-09-01T18:00:00'),(@y,@f,'20260901','20260905',1000,'2026-09-01T18:00:00'),(@z,@f,'20260901','20260905',800,'2026-09-01T18:00:00');
DECLARE @cy int=(SELECT Id FROM yys.Charge WHERE StayId=@y),@cz int=(SELECT Id FROM yys.Charge WHERE StayId=@z);
INSERT yys.Payment(ChargeId,Amount,RequestKey,PaidAt) VALUES
 (@cy,300,'40000000-0000-4000-8000-000000000001','20260905'),
 (@cy,200,'40000000-0000-4000-8000-000000000002','20260906'),
 (@cz,400,'40000000-0000-4000-8000-000000000003','20260910');
INSERT yys.PaymentReversal(PaymentId,Reason,ReversedAt) SELECT Id,N'Mükerrer makbuz','20260907' FROM yys.Payment WHERE Amount=200;
DECLARE @sampleLeaves TABLE(Id int PRIMARY KEY);
INSERT yys.LeaveRequest(StayId,StartAt,EndAt,Reason)
OUTPUT inserted.Id INTO @sampleLeaves VALUES
 (@x,'20261014','20261016',N'Aile ziyareti'),(@y,'20261012','20261013',N'Gezi'),(@y,'20261020','20261021',N'Sınav');
UPDATE yys.LeaveRequest SET [Status]=N'Bekliyor' WHERE StayId IN (@x,@y);
UPDATE yys.LeaveRequest SET [Status]=IIF(StayId=@x,N'Onaylandı',N'Reddedildi') WHERE StartAt<'20261017';
-- Yalnız bu işlemde oluşturulmuş kurgusal izinlerin örnek takvimini sabitle.
-- İşlemin gerçek denetim zamanı AuditEvent üzerinde olduğu gibi kalır.
UPDATE h SET Origin=N'Örnek',
 ChangedAt=DATEADD(minute,CASE h.[Status] WHEN N'Taslak' THEN 0 WHEN N'Bekliyor' THEN 1 ELSE 2 END,
                     CONVERT(datetime2(3),'2026-10-10T09:00:00'))
FROM yys.LeaveStatusHistory h JOIN @sampleLeaves f ON f.Id=h.LeaveRequestId
WHERE h.Origin=N'İşlem' AND h.AccountId IS NULL;
INSERT yys.GateEvent(StayId,Direction,EventAt) VALUES(@x,N'Çıkış','2026-10-14T08:30:00');
INSERT yys.Staff(Code,Name) VALUES('P01',N'Elif Aydın'),('P02',N'Kerem Doğan'),('P03',N'Selin Aksoy');
INSERT yys.Duty(Name) VALUES(N'Resepsiyon'),(N'Kat denetimi');
INSERT yys.StaffDuty(StaffId,DutyId,StartAt,EndAt)
SELECT s.Id,d.Id,v.t1,v.t2 FROM (VALUES
 ('P01',N'Kat denetimi','2026-10-14T08:00:00','2026-10-14T12:00:00'),
 ('P02',N'Resepsiyon','2026-10-14T12:00:00','2026-10-14T16:00:00'),
 ('P02',N'Resepsiyon','2026-10-15T08:00:00','2026-10-15T12:00:00')) v(code,duty,t1,t2)
 JOIN yys.Staff s ON s.Code=v.code JOIN yys.Duty d ON d.Name=v.duty;
IF (SELECT COUNT(*) FROM yys.Placement)<>4 THROW 51931,N'Küçük kümenin yerleştirme sayısı hatalı.',1;
