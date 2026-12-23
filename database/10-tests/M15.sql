-- M15 • Aynı iş kuralını yordam, süzülmüş benzersiz dizin ve tetikleyici düzeylerinde ayır.
-- Yalıtılmış SQL kümesinde procedures ve DB02 sonrasında veya örnek veri yüklendikten sonra çalışır.
IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]_%' OR NOT EXISTS (
    SELECT 1 FROM sys.extended_properties WHERE [class]=0 AND [name]=N'YYS.Project'
        AND CONVERT(nvarchar(128),[value])=N'yurt-v3:67ac3c4d:'+DB_NAME()
) THROW 51965,N'Yalıtılmış proje test veritabanı gerekli.',1;
IF @@TRANCOUNT<>0 OR (@@OPTIONS & 2)<>0
    THROW 51965,N'Açık veya örtük işlem olmayan ayrı bağlantı gerekli.',2;
SET NOCOUNT ON;
SET XACT_ABORT ON;

-- Vardiya çakışmasına güncel yetkili oturumla ulaş.
DECLARE @actor int, @loginVersion binary(8);
SELECT TOP(1) @actor=Id,@loginVersion=[Version] FROM yys.vActiveIdentity
WHERE [Role]=N'Yönetici' ORDER BY Id;
IF @actor IS NULL THROW 51965,N'Etkin yönetici gerekli.',14;
EXEC sys.sp_set_session_context N'AccountId',@actor;
EXEC sys.sp_set_session_context N'AccountVersion',@loginVersion;

DECLARE @at datetime2(3)=yys.LocalNow(), @student int, @stay int, @full int, @empty int,
        @other int, @otherPlacement int, @staff int, @duty int, @start datetime2(3), @finish datetime2(3);
-- Başlangıçları farklı tutarak UQ_Stay_1 ve UQ_Placement_1/2 ihlallerini dışla.
SELECT TOP (1) @student=s.StudentId,@stay=s.Id,@full=p.BedId
FROM yys.Stay s JOIN yys.Placement p ON p.StayId=s.Id
WHERE s.EndAt IS NULL AND p.EndAt IS NULL AND p.StartAt<@at
ORDER BY p.Id;
SELECT TOP (1) @other=p.StayId,@otherPlacement=p.Id
FROM yys.Placement p JOIN yys.Stay s ON s.Id=p.StayId
WHERE s.EndAt IS NULL AND p.EndAt IS NULL AND p.StayId<>@stay AND p.StartAt<@at
ORDER BY p.Id;
SELECT TOP (1) @empty=v.BedId FROM yys.vBeds v
WHERE v.[State]=N'Boş' AND NOT EXISTS (
    SELECT 1 FROM yys.Placement p WHERE p.BedId=v.BedId AND p.StartAt=@at
) ORDER BY v.BedId;
-- Yeni başlangıç, özgün vardiyanın içinde ve UQ_StaffDuty_1 anahtarından farklıdır.
SELECT TOP (1) @staff=StaffId,@duty=DutyId,@start=DATEADD(millisecond,1,StartAt),@finish=EndAt
FROM yys.StaffDuty WHERE CancelledAt IS NULL AND DATEDIFF_BIG(millisecond,StartAt,EndAt)>1 ORDER BY Id;
IF @stay IS NULL OR @other IS NULL OR @empty IS NULL OR @staff IS NULL
    THROW 51965,N'İki açık yerleştirme, bir boş yatak ve bir vardiya gerekli.',3;

-- Sayım yerine tüm satırları iki yönde karşılaştır. Geri alınan kimlik tahsisleri iş kaydı değildir.
SELECT * INTO #M15Stay FROM yys.Stay;
SELECT * INTO #M15Placement FROM yys.Placement;
SELECT * INTO #M15StaffDuty FROM yys.StaffDuty;
SELECT * INTO #M15Audit FROM yys.AuditEvent;
SELECT * INTO #M15Beds FROM yys.vBeds;

DECLARE @cases TABLE (
    Seq int PRIMARY KEY, Kind nvarchar(16), Expected int, Target sysname, ParentTable sysname NULL
);
INSERT @cases VALUES
    (1,N'Yordam',51002,N'usp_CheckIn',NULL),
    (2,N'Dizin',2601,N'UX_Stay_Open',N'Stay'),
    (3,N'Dizin',2601,N'UX_Placement_Bed',N'Placement'),
    (4,N'Dizin',2601,N'UX_Placement_Stay',N'Placement'),
    (5,N'Yordam',51007,N'usp_Assign',NULL),
    (6,N'Tetikleyici',51007,N'tr_StaffDuty',NULL);

DECLARE @results TABLE (
    Sira int PRIMARY KEY, Katman nvarchar(16), Hata int, HataYordami sysname NULL,
    Dizin sysname NULL, HataSatiri int, YakalananIslemDurumu int, AcikIslem int,
    SonDurum int, Kayitlar nvarchar(16), HataMetni nvarchar(4000)
);
DECLARE @seq int=1,@kind nvarchar(16),@expected int,@target sysname,@parent sysname,
        @attempt bit,@number int,@source sysname,@line int,@message nvarchar(4000),
        @caughtState int,@pending int,@actualIndex sysname,@finalCount int,@finalState int;
WHILE @seq<=6
BEGIN
    SELECT @kind=Kind,@expected=Expected,@target=Target,@parent=ParentTable FROM @cases WHERE Seq=@seq;
    SELECT @attempt=0,@actualIndex=NULL;
    BEGIN TRY
        -- Yordamlar dış işlemi 51011 ile reddeder ve kendi işlemlerini geri alır.
        IF @kind<>N'Yordam' BEGIN TRANSACTION;
        IF @seq=3
        BEGIN
            -- İkinci konaklamanın mevcut yatağını yalnızca bu işlemde serbest bırak.
            -- Böylece dolu yatak denemesinde UX_Placement_Stay engeli oluşmaz.
            UPDATE yys.Placement SET EndAt=@at WHERE Id=@otherPlacement AND EndAt IS NULL;
            IF @@ROWCOUNT<>1 OR EXISTS (SELECT 1 FROM yys.Placement WHERE StayId=@other AND EndAt IS NULL)
                THROW 51965,N'İkinci konaklama dizin sınamasına hazırlanamadı.',4;
        END;
        SET @attempt=1;
        IF @seq=1
            EXEC yys.usp_CheckIn @student,@empty;
        ELSE IF @seq=2
            INSERT yys.Stay(StudentId,StartAt) VALUES(@student,@at);
        ELSE IF @seq=3
            INSERT yys.Placement(StayId,BedId,StartAt) VALUES(@other,@full,@at);
        ELSE IF @seq=4
            INSERT yys.Placement(StayId,BedId,StartAt) VALUES(@stay,@empty,@at);
        ELSE IF @seq=5
            EXEC yys.usp_Assign @staff,@duty,@start,@finish;
        ELSE
            INSERT yys.StaffDuty(StaffId,DutyId,StartAt,EndAt) VALUES(@staff,@duty,@start,@finish);
        THROW 51965,N'Geçersiz işlem beklenen katmanda reddedilmedi.',5;
    END TRY
    BEGIN CATCH
        SELECT @number=ERROR_NUMBER(),@source=ERROR_PROCEDURE(),@line=ERROR_LINE(),
               @message=ERROR_MESSAGE(),@caughtState=XACT_STATE(),@pending=@@TRANCOUNT;
        IF @@TRANCOUNT>0 ROLLBACK;
        IF @attempt<>1 OR @number<>@expected THROW;
        IF @kind=N'Yordam' AND (@caughtState<>0 OR @pending<>0)
            THROW 51965,N'Yordam kendi işlemini geri almadı.',6;
        IF @kind=N'Dizin'
        BEGIN
            -- 2601 tek başına yeterli kanıt değildir. Sunucu iletisindeki gerçek dizini katalogdan bul.
            SELECT @actualIndex=i.[name] FROM sys.indexes i
            WHERE i.object_id=OBJECT_ID(N'yys.'+@parent)
                AND i.is_unique=1 AND i.has_filter=1 AND i.is_disabled=0
                AND CHARINDEX(i.[name],@message)>0;
            IF @source IS NOT NULL OR @actualIndex IS NULL OR @actualIndex<>@target THROW;
        END
        ELSE IF ISNULL(PARSENAME(@source,1),N'')<>@target
             OR ISNULL(PARSENAME(@source,2),N'yys')<>N'yys' THROW;
    END CATCH;

    SELECT @finalCount=@@TRANCOUNT,@finalState=XACT_STATE();
    IF @finalCount<>0 OR @finalState<>0
        THROW 51965,N'Sınama sonunda açık işlem kaldı.',7;
    IF EXISTS (SELECT * FROM yys.Stay EXCEPT SELECT * FROM #M15Stay)
       OR EXISTS (SELECT * FROM #M15Stay EXCEPT SELECT * FROM yys.Stay)
       OR EXISTS (SELECT * FROM yys.Placement EXCEPT SELECT * FROM #M15Placement)
       OR EXISTS (SELECT * FROM #M15Placement EXCEPT SELECT * FROM yys.Placement)
       OR EXISTS (SELECT * FROM yys.StaffDuty EXCEPT SELECT * FROM #M15StaffDuty)
       OR EXISTS (SELECT * FROM #M15StaffDuty EXCEPT SELECT * FROM yys.StaffDuty)
       OR EXISTS (SELECT * FROM yys.AuditEvent EXCEPT SELECT * FROM #M15Audit)
       OR EXISTS (SELECT * FROM #M15Audit EXCEPT SELECT * FROM yys.AuditEvent)
       OR EXISTS (SELECT * FROM yys.vBeds EXCEPT SELECT * FROM #M15Beds)
       OR EXISTS (SELECT * FROM #M15Beds EXCEPT SELECT * FROM yys.vBeds)
        THROW 51965,N'Redden sonra konaklama, yerleştirme, vardiya, iz veya yatak durumu değişti.',8;
    INSERT @results VALUES(@seq,@kind,@number,@source,@actualIndex,@line,@caughtState,
                           @finalCount,@finalState,N'Değişmedi',@message);
    SET @seq+=1;
END;
SELECT N'M15' AS Test,* FROM @results ORDER BY Sira;
DROP TABLE #M15Stay,#M15Placement,#M15StaffDuty,#M15Audit,#M15Beds;
