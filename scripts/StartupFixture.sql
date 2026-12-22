-- Yalnızca büyük ve yalıtılmış test örneği. Sunucuya ya da kullanıcıya ait değerler döndürülmez.
IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]_%' OR NOT EXISTS (
    SELECT 1 FROM sys.extended_properties WHERE [class]=0 AND [name]=N'YYS.Project'
    AND CONVERT(nvarchar(128),[value])=N'yurt-v3:67ac3c4d:'+DB_NAME()
) THROW 51966,N'Yalıtılmış test hedefi gerekli.',1;
IF (SELECT COUNT(*) FROM yys.Student)<300
    THROW 51966,N'Ölçüm için geniş örnek veri gerekli.',2;

-- SQL kimlikleri, sürüm baytları, otomatik olay zamanları ve hesap bilgilerini dışarıda bırak.
-- Doğal anahtarlar aynı örneğin ayrı bir kurulumuyla da karşılaştırılabilir.
DECLARE @facts nvarchar(max);
;WITH residents AS (
    SELECT s.Id,u.[Number] student,s.StartAt admission,s.EndAt departure
    FROM yys.Stay s JOIN yys.Student u ON u.Id=s.StudentId
), bills AS (
    SELECT c.Id,s.student,s.admission,f.[Name] fee,c.[Period],c.DueDate,c.Amount
    FROM yys.Charge c JOIN residents s ON s.Id=c.StayId JOIN yys.FeeType f ON f.Id=c.FeeTypeId
)
SELECT @facts=(
    SELECT
        (SELECT [Number],FirstName,LastName,BirthDate,Phone FROM yys.Student
            ORDER BY [Number] FOR JSON PATH, INCLUDE_NULL_VALUES) AS students,
        (SELECT b.Code building,b.[Name],r.[Number] room,r.Enabled roomEnabled,
                d.Code bed,d.Enabled bedEnabled
            FROM yys.[Block] b LEFT JOIN yys.Room r ON r.BlockId=b.Id
            LEFT JOIN yys.Bed d ON d.RoomId=r.Id
            ORDER BY b.Code,r.[Number],d.Code FOR JSON PATH, INCLUDE_NULL_VALUES) AS inventory,
        (SELECT student,admission,departure FROM residents
            ORDER BY student,admission FOR JSON PATH, INCLUDE_NULL_VALUES) AS stays,
        (SELECT s.student,s.admission,b.Code building,r.[Number] room,d.Code bed,p.StartAt,p.EndAt
            FROM yys.Placement p JOIN residents s ON s.Id=p.StayId JOIN yys.Bed d ON d.Id=p.BedId
            JOIN yys.Room r ON r.Id=d.RoomId JOIN yys.[Block] b ON b.Id=r.BlockId
            ORDER BY s.student,s.admission,p.StartAt FOR JSON PATH, INCLUDE_NULL_VALUES) AS placements,
        (SELECT student,admission,fee,[Period],DueDate,Amount FROM bills
            ORDER BY student,admission,fee,[Period] FOR JSON PATH) AS charges,
        (SELECT c.student,c.admission,c.fee,c.[Period],p.PaidAt,p.Amount,v.ReversedAt,v.Reason
            FROM yys.Payment p JOIN bills c ON c.Id=p.ChargeId
            LEFT JOIN yys.PaymentReversal v ON v.PaymentId=p.Id
            ORDER BY c.student,c.admission,c.fee,c.[Period],p.PaidAt,p.Amount,v.ReversedAt,v.Reason
            FOR JSON PATH, INCLUDE_NULL_VALUES) AS payments,
        (SELECT s.student,s.admission,l.StartAt,l.EndAt,l.[Status],l.Reason
            FROM yys.LeaveRequest l JOIN residents s ON s.Id=l.StayId
            ORDER BY s.student,s.admission,l.StartAt,l.EndAt,l.[Status],l.Reason FOR JSON PATH) AS leaves,
        (SELECT s.student,s.admission,g.Direction,g.EventAt
            FROM yys.GateEvent g JOIN residents s ON s.Id=g.StayId
            ORDER BY s.student,s.admission,g.EventAt FOR JSON PATH) AS gates,
        (SELECT t.Code,t.[Name],d.[Name] duty,a.StartAt,a.EndAt
            FROM yys.Staff t LEFT JOIN yys.StaffDuty a ON a.StaffId=t.Id
            LEFT JOIN yys.Duty d ON d.Id=a.DutyId
            ORDER BY t.Code,a.StartAt FOR JSON PATH, INCLUDE_NULL_VALUES) AS assignments,
        (SELECT [Name] FROM yys.Duty ORDER BY [Name] FOR JSON PATH) AS duties,
        (SELECT [Name] FROM yys.FeeType ORDER BY [Name] FOR JSON PATH) AS fees
    FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
);
SELECT CONVERT(varchar(64),HASHBYTES('SHA2_256',@facts),2),
    (SELECT COUNT_BIG(*) FROM yys.Student),
    (SELECT COUNT_BIG(*) FROM yys.[Block]),
    (SELECT COUNT_BIG(*) FROM yys.Room),
    (SELECT COUNT_BIG(*) FROM yys.Bed),
    (SELECT COUNT_BIG(*) FROM yys.Stay),
    (SELECT COUNT_BIG(*) FROM yys.Placement),
    (SELECT COUNT_BIG(*) FROM yys.Charge),
    (SELECT COUNT_BIG(*) FROM yys.Payment),
    (SELECT COUNT_BIG(*) FROM yys.LeaveRequest),
    (SELECT COUNT_BIG(*) FROM yys.GateEvent),
    (SELECT COUNT_BIG(*) FROM yys.StaffDuty),
    (SELECT COUNT_BIG(*) FROM yys.vBeds WHERE [State]=N'Dolu'),
    (SELECT COUNT_BIG(*) FROM yys.vBeds WHERE [State]=N'Boş');
