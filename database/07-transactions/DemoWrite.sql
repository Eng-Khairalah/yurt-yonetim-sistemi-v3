-- Yalnız yeni, geniş örnekle kurulmuş ve başka işlem yapılmamış test kopyası içindir.
-- SSMS'de aşağıdaki hedefi seçili test veritabanının tam adıyla değiştirin.
-- Dosyayı tek parça çalıştırın. Invoke-YysSql hedefi kendisi doldurur.
DECLARE @target sysname = N'$(Db)';
IF @target COLLATE Latin1_General_100_BIN2 NOT LIKE N'YYS[_]V3[_]Test[_]_%'
   OR SUBSTRING(@target, 13, 128) COLLATE Latin1_General_100_BIN2 LIKE N'%[^A-Za-z0-9_]%'
   OR DB_NAME() COLLATE Latin1_General_100_BIN2 <> @target
   OR ISNULL(CONVERT(nvarchar(128), SERVERPROPERTY('ServerName')), N'')
      <> CONCAT(CONVERT(nvarchar(128), SERVERPROPERTY('MachineName')), N'\SQLEXPRESS')
   OR NOT EXISTS (
       SELECT 1 FROM sys.extended_properties
       WHERE [class] = 0 AND [name] = N'YYS.Project'
         AND CONVERT(nvarchar(128), [value]) = N'yurt-v3:67ac3c4d:' + @target
   )
    THROW 51951, N'Seçilen sunucu, test veritabanı veya proje kimliği uyuşmuyor.', 1;
IF @@TRANCOUNT <> 0 OR (@@OPTIONS & 2) <> 0
    THROW 51951, N'Yeni bağlantı açın ve örtük işlemleri kapatın.', 2;
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @student int, @stay int, @old int, @bed int, @charge int;
SELECT @student = s.Id, @stay = b.StayId, @old = b.PlacementId
FROM yys.Student s JOIN yys.vBeds b ON b.StudentId = s.Id
WHERE s.[Number] = N'1042' AND b.BlockCode=N'A' AND b.RoomNumber=N'101' AND b.BedCode=N'02' AND b.[State] = N'Dolu';
SELECT @bed = BedId FROM yys.vBeds WHERE BlockCode=N'B' AND RoomNumber=N'204' AND BedCode=N'01' AND [State] = N'Boş';
SELECT @charge = ChargeId FROM yys.vBalances
WHERE StudentId = @student AND StayId = @stay AND Amount = 1000 AND Balance = 1000;
IF @old IS NULL OR @bed IS NULL OR @charge IS NULL
   OR (SELECT COUNT(*) FROM yys.vBalances WHERE StudentId = @student) <> 1
   OR EXISTS (SELECT 1 FROM yys.Payment WHERE ChargeId = @charge)
   OR (SELECT COUNT(*) FROM yys.Student) <> 304
   OR (SELECT COUNT(*) FROM yys.Placement) <> 244
   OR (SELECT COUNT(*) FROM yys.Payment) <> 403
   OR (SELECT COUNT(*) FROM yys.AuditEvent) <> 2554
    THROW 51951, N'Başlangıç verisi değişmiş. Yeni test kopyası kurun.', 3;

-- Web uygulamasındaki gibi iki bağımsız işlem. Yordamlar kendi işlemlerini yönetir.
EXEC yys.usp_TransferBed @PlacementId = @old, @BedId = @bed;
IF NOT EXISTS (
    SELECT 1 FROM yys.Placement p JOIN yys.Placement q ON q.StayId = p.StayId
    WHERE p.Id = @old AND p.EndAt = q.StartAt AND q.BedId = @bed AND q.EndAt IS NULL
) OR NOT EXISTS (SELECT 1 FROM yys.vBeds WHERE BlockCode=N'A' AND RoomNumber=N'101' AND BedCode=N'02' AND [State] = N'Boş')
    THROW 51952, N'Devir sonucu beklenenden farklı.', 1;

DECLARE @key uniqueidentifier = NEWID();
EXEC yys.usp_Payment @ChargeId = @charge, @Amount = 300.00, @RequestKey = @key;
IF (SELECT COUNT(*) FROM yys.Payment WHERE ChargeId = @charge) <> 1
   OR NOT EXISTS (SELECT 1 FROM yys.vBalances WHERE ChargeId = @charge AND Paid = 300 AND Balance = 700)
    THROW 51952, N'Tahsilat sonucu beklenenden farklı.', 2;
IF @@TRANCOUNT <> 0 OR XACT_STATE() <> 0
    THROW 51952, N'Açık işlem kaldı.', 3;
PRINT N'1042 • Devir tamamlandı. Bir makbuz, 300 TL ödeme, 700 TL bakiye. Açık işlem yok.';
