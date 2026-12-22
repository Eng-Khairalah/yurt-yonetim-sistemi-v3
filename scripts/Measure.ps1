#requires -Version 7.0
param(
    [string]$Database = 'YYS_V3_Demo',
    [ValidateRange(5, 200)][int]$Repeats = 30
)
$ErrorActionPreference = 'Stop'
if ($Database -cnotmatch '^YYS_V3_(Demo|Test_[a-zA-Z0-9_]{1,50}|Demo_[a-zA-Z0-9_]{1,50})$') {
    throw 'Ölçüm için gösterim veya test veritabanı seçin.'
}
. "$PSScriptRoot/Sql.ps1"
# Tek oturum, yalnız okuma. Her sorgunun ilk turunu önbellek ısınması için dışarıda bırak.
# Süre SQL Server içinde ölçülür, HTTP ve sonuçların ağ üzerinden aktarımı hariçtir.
$query = @"
IF (SELECT COUNT(*) FROM yys.Student) < 300 THROW 51941,N'Ölçüm geniş örnek veri gerektirir.',1;
SELECT DB_NAME() AS Hedef,
    (SELECT COUNT(*) FROM yys.Student) AS Ogrenci,
    (SELECT COUNT(*) FROM yys.Room) AS Oda,
    (SELECT COUNT(*) FROM yys.Bed) AS Yatak,
    (SELECT COUNT(*) FROM yys.Stay) AS Konaklama,
    (SELECT COUNT(*) FROM yys.Placement) AS Atama,
    (SELECT COUNT(*) FROM yys.Charge) AS Tahakkuk,
    (SELECT COUNT(*) FROM yys.Payment) AS Makbuz;
DECLARE @samples TABLE (Operation nvarchar(60),ElapsedUs bigint,Results int);
DECLARE @i int=0,@start datetime2(7),@elapsed bigint,@count int,@term nvarchar(150)=N'İr';
WHILE @i <= $Repeats
BEGIN
    SET @start=SYSUTCDATETIME();
    SELECT BedId,Label,BlockId,RoomId INTO #FreeBeds FROM yys.vBeds WHERE [State]=N'Boş';
    SET @count=@@ROWCOUNT;
    SET @elapsed=DATEDIFF_BIG(microsecond,@start,SYSUTCDATETIME());
    IF @i>0 INSERT @samples VALUES(N'Boş yataklar',@elapsed,@count);
    DROP TABLE #FreeBeds;

    SET @start=SYSUTCDATETIME();
    SELECT StudentId, SUM(Amount) AS Total, SUM(Paid) AS Paid, SUM(Balance) AS Balance
    INTO #Balances FROM yys.vBalances GROUP BY StudentId;
    SET @count=@@ROWCOUNT;
    SET @elapsed=DATEDIFF_BIG(microsecond,@start,SYSUTCDATETIME());
    IF @i>0 INSERT @samples VALUES(N'Öğrenci bakiyeleri',@elapsed,@count);
    DROP TABLE #Balances;

    -- Öğrenci diziniyle aynı ad, numara ve yatak üzerinde alt dize araması.
    SET @start=SYSUTCDATETIME();
    SELECT s.Id,s.[Number],CONCAT(s.FirstName,N' ',s.LastName) AS FullName,b.Label,
           ISNULL(m.Balance,0) AS Balance INTO #Matched
    FROM yys.Student s
    LEFT JOIN yys.Stay h ON h.StudentId=s.Id AND h.EndAt IS NULL
    LEFT JOIN yys.vBeds b ON b.StayId=h.Id
    LEFT JOIN (SELECT StudentId,SUM(Balance) AS Balance FROM yys.vBalances GROUP BY StudentId) m ON m.StudentId=s.Id
    WHERE CHARINDEX(@term,s.[Number])>0 OR CHARINDEX(@term,CONCAT(s.FirstName,N' ',s.LastName))>0
       OR (b.BedId IS NOT NULL AND CHARINDEX(@term,CONCAT(b.BlockCode,b.RoomNumber,N'-',b.BedCode))>0);
    SELECT @count=COUNT(*) FROM #Matched;
    SELECT TOP (20) * INTO #Page FROM #Matched ORDER BY [Number],Id;
    SET @elapsed=DATEDIFF_BIG(microsecond,@start,SYSUTCDATETIME());
    IF @i>0 INSERT @samples VALUES(N'Öğrenci arama (İr)',@elapsed,@count);
    DROP TABLE #Matched,#Page;
    SET @i+=1;
END;
SELECT Operation AS Islem,COUNT(*) AS Tekrar,MIN(Results) AS EnAzSatir,MAX(Results) AS EnCokSatir,
    CONVERT(decimal(12,3),MIN(ElapsedUs)/1000.0) AS EnAzMs,
    CONVERT(decimal(12,3),AVG(ElapsedUs/1000.0)) AS OrtalamaMs,
    CONVERT(decimal(12,3),MAX(ElapsedUs)/1000.0) AS EnCokMs
FROM @samples GROUP BY Operation ORDER BY Operation;
"@
Write-Output 'SQL Server süreleri (ms). İlk tur, API ve ağ süresi hariç. Geçici sonuç tablolarının oluşturulması dahil.'
Invoke-YysSql $Database $query
