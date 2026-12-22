-- Küçük örnekten sonra çalıştırılır. Referans anı 15 Ekim 2026, saat 12.00.
-- Öğrenci numaraları 2001–2300 aralığındadır. Adlar kurgusal birleşimlerdir.
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() NOT LIKE N'YYS[_]V3[_]%' OR NOT EXISTS (
    SELECT 1 FROM sys.extended_properties WHERE class=0 AND name=N'YYS.Project'
    AND CONVERT(nvarchar(128),value)=N'yurt-v3:67ac3c4d:'+DB_NAME()
) THROW 51930,N'Gösterim verisi yalnızca proje veritabanına yüklenebilir.',1;
IF @@TRANCOUNT<>0 THROW 51930,N'Gösterim verisi için ayrı bağlantı kullanın.',1;

BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @lock int;
    EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
    IF @lock<0 THROW 51930,N'Gösterim verisi kilidi alınamadı.',1;
    DECLARE @fee int=(SELECT Id FROM yys.FeeType WHERE Name=N'Yurt');
    IF @fee IS NULL OR NOT EXISTS(SELECT 1 FROM yys.Student WHERE [Number]=N'1042')
        THROW 51930,N'Önce küçük örnek veriyi kurun.',1;

    DECLARE @b TABLE (k int PRIMARY KEY,Code nvarchar(12) UNIQUE,Name nvarchar(80));
    INSERT @b VALUES (0,N'C',N'Çınar'),(1,N'D',N'Defne'),(2,N'E',N'Erguvan'),(3,N'F',N'Fidan');
    DECLARE @n TABLE (n int PRIMARY KEY,No nvarchar(20) UNIQUE);
    ;WITH digit(d) AS (SELECT d FROM (VALUES(0),(1),(2),(3),(4),(5),(6),(7),(8),(9)) t(d)),
    numbers(n) AS (SELECT h.d*100+t.d*10+u.d FROM digit h CROSS JOIN digit t CROSS JOIN digit u WHERE h.d<3)
    INSERT @n SELECT n,CONVERT(nvarchar(20),2001+n) FROM numbers;
    DECLARE @known int=(SELECT COUNT(*) FROM @n n JOIN yys.Student s ON s.[Number]=n.No),
            @blocks int=(SELECT COUNT(*) FROM @b b JOIN yys.Block x ON x.Code=b.Code);
    IF @known=300 AND @blocks=4
    BEGIN
        COMMIT;
        PRINT N'Geniş gösterim verisi zaten mevcut. Değişiklik yapılmadı.';
        RETURN;
    END;
    IF @known<>0 OR @blocks<>0 THROW 51930,N'Öğrenci numarası veya bina kodu kullanımda. Yeni gösterim veritabanı seçin.',1;

    INSERT yys.Block(Code,Name) SELECT Code,Name FROM @b;
    INSERT yys.Room(BlockId,[Number])
    SELECT x.Id,CONVERT(nvarchar(12),101+n.n)
    FROM @b b JOIN yys.Block x ON x.Code=b.Code CROSS JOIN @n n WHERE n.n<24;
    INSERT yys.Bed(RoomId,Code,Enabled)
    SELECT r.Id,z.Code,CASE WHEN r.[Number] IN (N'120',N'124') AND z.Code=N'04' THEN 0 ELSE 1 END
    FROM @b b JOIN yys.Block x ON x.Code=b.Code JOIN yys.Room r ON r.BlockId=x.Id
    CROSS JOIN (VALUES(N'01'),(N'02'),(N'03'),(N'04')) z(Code);

    INSERT yys.Student([Number],FirstName,LastName,BirthDate)
    SELECT n.No,a.ad,s.soyad,DATEADD(day,(n.n*137)%1800,CONVERT(date,'20020101'))
    FROM @n n JOIN (VALUES
        (0,N'Gökçe'),(1,N'Bora'),(2,N'İrem'),(3,N'Ömer'),(4,N'Yağmur'),(5,N'Ege'),
        (6,N'Zeynep'),(7,N'Utku'),(8,N'Şirin'),(9,N'Kaan'),(10,N'Elif'),(11,N'Emir'),
        (12,N'Ülkü'),(13,N'Oğuz'),(14,N'Deniz'),(15,N'Arda'),(16,N'Çiğdem'),(17,N'Mert'),
        (18,N'Selin'),(19,N'Kerem')) a(i,ad) ON a.i=n.n%20
    JOIN (VALUES
        (0,N'Taş'),(1,N'Özdemir'),(2,N'Aydın'),(3,N'Güneş'),(4,N'Çelik'),(5,N'Dağ'),
        (6,N'İnce'),(7,N'Kılıç'),(8,N'Uçar'),(9,N'Yıldırım'),(10,N'Ünal'),(11,N'Şen'),
        (12,N'Karaca'),(13,N'Gür'),(14,N'Aksoy')) s(i,soyad) ON s.i=(n.n/20+n.n%20)%15;

    -- Her binada ilk 12 oda tam, sonraki 6 oda yarı dolu, son 6 oda boş.
    INSERT yys.Stay(StudentId,StartAt)
    SELECT s.Id,DATEADD(minute,n.n*2,CONVERT(datetime2(3),'2026-09-01T08:00:00'))
    FROM @n n JOIN yys.Student s ON s.[Number]=n.No WHERE n.n<240;
    DECLARE @active TABLE (n int PRIMARY KEY,StayId int UNIQUE,StartAt datetime2(3));
    INSERT @active SELECT n.n,h.Id,h.StartAt FROM @n n JOIN yys.Student s ON s.[Number]=n.No
    JOIN yys.Stay h ON h.StudentId=s.Id;
    INSERT yys.Placement(StayId,BedId,StartAt)
    SELECT a.StayId,d.Id,a.StartAt FROM @active a JOIN @b b ON b.k=a.n/60
    JOIN yys.Block x ON x.Code=b.Code
    JOIN yys.Room r ON r.BlockId=x.Id AND r.[Number]=CONVERT(nvarchar(12),
        CASE WHEN a.n%60<48 THEN 101+a.n%60/4 ELSE 113+(a.n%60-48)/2 END)
    JOIN yys.Bed d ON d.RoomId=r.Id AND d.Code=CONCAT(N'0',1+CASE WHEN a.n%60<48 THEN a.n%4 ELSE a.n%2 END);
    IF (SELECT COUNT(*) FROM @active a JOIN yys.Placement p ON p.StayId=a.StayId)<>240
        THROW 51931,N'Yerleştirme sayısı beklenenden farklı.',1;

    INSERT yys.Charge(StayId,FeeTypeId,[Period],DueDate,Amount,IssuedAt)
    SELECT a.StayId,@fee,p.dt,DATEADD(day,4,p.dt),1000,
           DATEADD(hour,18,CONVERT(datetime2(3),p.dt)) FROM @active a
    CROSS JOIN (VALUES(CONVERT(date,'20260901')),(CONVERT(date,'20261001'))) p(dt);
    -- Eylül tam ödendi. Ekim ayında eşit sayıda tam, yarım ve ödenmemiş tahakkuk var.
    INSERT yys.Payment(ChargeId,Amount,RequestKey,PaidAt)
    SELECT c.Id,CASE WHEN MONTH(c.[Period])=10 AND a.n%3=1 THEN 500 ELSE 1000 END,
        CONVERT(uniqueidentifier,CONCAT('20261015-0000-4000-8000-',100000000000+MONTH(c.[Period])*1000+a.n)),
        DATEADD(minute,a.n,DATEADD(hour,10,CONVERT(datetime2(3),c.DueDate)))
    FROM @active a JOIN yys.Charge c ON c.StayId=a.StayId
    WHERE MONTH(c.[Period])=9 OR a.n%3<>2;

    DECLARE @sampleLeaves TABLE(Id int PRIMARY KEY);
    INSERT yys.LeaveRequest(StayId,StartAt,EndAt,Reason)
    OUTPUT inserted.Id INTO @sampleLeaves
    SELECT a.StayId,'2026-10-14T12:00:00','2026-10-16T18:00:00',N'Aile ziyareti'
    FROM @active a WHERE a.n%12 IN (0,1);
    INSERT yys.LeaveRequest(StayId,StartAt,EndAt,Reason)
    OUTPUT inserted.Id INTO @sampleLeaves
    SELECT a.StayId,'2026-10-20T09:00:00','2026-10-21T20:00:00',N'Üniversiteler arası etkinlik'
    FROM @active a WHERE a.n%12 IN (2,3);
    UPDATE l SET [Status]=N'Bekliyor' FROM yys.LeaveRequest l JOIN @active a ON a.StayId=l.StayId WHERE a.n%12<>3;
    UPDATE l SET [Status]=CASE WHEN a.n%12=0 THEN N'Onaylandı' ELSE N'Reddedildi' END
    FROM yys.LeaveRequest l JOIN @active a ON a.StayId=l.StayId WHERE a.n%12 IN (0,1);

    -- Yalnız bu işlemde oluşturulmuş kurgusal izinlerin örnek takvimini sabitle.
    -- İşlemin gerçek denetim zamanı AuditEvent üzerinde olduğu gibi kalır.
    UPDATE h SET Origin=N'Örnek',
     ChangedAt=DATEADD(minute,CASE h.[Status] WHEN N'Taslak' THEN 0 WHEN N'Bekliyor' THEN 1 ELSE 2 END,
                         CONVERT(datetime2(3),'2026-10-10T09:00:00'))
    FROM yys.LeaveStatusHistory h JOIN @sampleLeaves f ON f.Id=h.LeaveRequestId
    WHERE h.Origin=N'İşlem' AND h.AccountId IS NULL;

    INSERT yys.GateEvent(StayId,Direction,EventAt)
    SELECT a.StayId,g.yon,DATEADD(minute,a.n%55,CONVERT(datetime2(3),g.an))
    FROM @active a CROSS JOIN (VALUES(N'Çıkış','2026-10-12T08:00:00'),(N'Giriş','2026-10-12T17:00:00')) g(yon,an);
    INSERT yys.GateEvent(StayId,Direction,EventAt)
    SELECT StayId,N'Çıkış',DATEADD(minute,n%55,CONVERT(datetime2(3),'2026-10-14T12:00:00'))
    FROM @active WHERE n%12=0;
    COMMIT;
    PRINT N'Gösterim verisi eklendi. 300 öğrenci, 240 konaklama, 480 tahakkuk, 400 ödeme, 80 izin, 500 hareket.';
END TRY
BEGIN CATCH
    IF XACT_STATE()<>0 ROLLBACK;
    THROW;
END CATCH;
