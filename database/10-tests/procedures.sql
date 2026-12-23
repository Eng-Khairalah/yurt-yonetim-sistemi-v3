-- Yordam örnekleri • Şeması tam, yalıtılmış bir SQL Server test veritabanında tek parça çalıştırın.
-- Bu betik her koşumda yeni bir kurgu ekler. Önceden var olan kayıtları değiştirmez.
IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]_%' OR NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE [class]=0 AND [name]=N'YYS.Project'
      AND CONVERT(nvarchar(128),[value])=N'yurt-v3:67ac3c4d:'+DB_NAME()
) THROW 51940,N'Bu örnekler yalnızca projenin test veritabanında çalışır.',1;
IF @@TRANCOUNT<>0 OR (@@OPTIONS & 2)<>0
    THROW 51940,N'Yeni bağlantı açın ve örtük işlemleri kapatın.',2;
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @tag nvarchar(12)=N'SP'+LEFT(REPLACE(CONVERT(nvarchar(36),NEWID()),N'-',N''),10);
DECLARE @other nvarchar(20)=@tag+N'2', @version binary(8), @missing int=-1;
INSERT yys.Staff(Code,[Name]) VALUES(@tag+N'X',N'Yordam sınaması');
DECLARE @loginStaff int=SCOPE_IDENTITY();
INSERT yys.Account(StaffId,Username,PasswordHash,[Role])
VALUES(@loginStaff,@tag,CONVERT(nvarchar(36),NEWID()),N'Yönetici');
DECLARE @actor int=SCOPE_IDENTITY();
-- Askıya alma örneği tek başına da son müdürü korur.
IF NOT EXISTS(SELECT 1 FROM yys.Account WHERE Id<>@actor AND [Role]=N'Yönetici' AND Enabled=1)
BEGIN
 INSERT yys.Staff(Code,[Name]) VALUES(@tag+N'Y',N'İkinci yönetici');
 INSERT yys.Account(StaffId,Username,PasswordHash,[Role])
 VALUES(SCOPE_IDENTITY(),@tag+N'Y',CONVERT(nvarchar(36),NEWID()),N'Yönetici');
END;
EXEC sys.sp_set_session_context @key=N'AccountId',@value=@actor;
DECLARE @loginVersion binary(8)=(SELECT [Version] FROM yys.Account WHERE Id=@actor);
EXEC sys.sp_set_session_context @key=N'AccountVersion',@value=@loginVersion;
EXEC yys.usp_Block @tag, N'Yordam deneme binası';
DECLARE @block int=(SELECT Id FROM yys.Block WHERE Code=@tag);
BEGIN TRY
    EXEC yys.usp_Block @tag,N'Aynı kod';
    THROW 51940, N'Yinelenen bina kodu kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (2627) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Yinelenen bina kodu reddedildi. Hata ', ERROR_NUMBER());
END CATCH;

EXEC yys.usp_Room @block,N'301';
DECLARE @room int=(SELECT Id FROM yys.Room WHERE BlockId=@block AND [Number]=N'301');
EXEC yys.usp_Bed @room,N'01';
EXEC yys.usp_Bed @room,N'02';
EXEC yys.usp_Bed @room,N'03',0;
DECLARE @a int=(SELECT Id FROM yys.Bed WHERE RoomId=@room AND Code=N'01'),
        @b int=(SELECT Id FROM yys.Bed WHERE RoomId=@room AND Code=N'02'),
        @c int=(SELECT Id FROM yys.Bed WHERE RoomId=@room AND Code=N'03');
EXEC yys.usp_Student @tag,N'İdil',N'Örnek','20040229';
EXEC yys.usp_Student @other,N'Çağrı',N'Örnek','20030316';
DECLARE @student int=(SELECT Id FROM yys.Student WHERE [Number]=@tag),
        @student2 int=(SELECT Id FROM yys.Student WHERE [Number]=@other);
SELECT @version=[Version] FROM yys.Student WHERE Id=@student;
EXEC yys.usp_Student @tag,N'İdil',N'Örneksoy','20040229',NULL,@student,@version;
BEGIN TRY
    EXEC yys.usp_Student @tag,N'İdil',N'Eski','20040229',NULL,@student,@version;
    THROW 51940, N'Eski öğrenci sürümü kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51003) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Eski öğrenci sürümü reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
IF NOT EXISTS (SELECT 1 FROM yys.Student WHERE Id=@student AND LastName=N'Örneksoy')
    THROW 51940,N'Öğrenci düzenlemesi korunmadı.',3;

-- DB02 • Konaklama ve yatak aynı anda açılır. Bakımdaki ve dolu yerler seçilemez.
EXEC yys.usp_CheckIn @student,@a;
DECLARE @stay int=(SELECT Id FROM yys.Stay WHERE StudentId=@student AND EndAt IS NULL);
DECLARE @old int=(SELECT Id FROM yys.Placement WHERE StayId=@stay AND BedId=@a AND EndAt IS NULL);
BEGIN TRY
    EXEC yys.usp_CheckIn @student2,@a;
    THROW 51940, N'Dolu yatağa giriş kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51005) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Dolu yatağa giriş reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
BEGIN TRY
    EXEC yys.usp_CheckIn @student,@b;
    THROW 51940, N'Aynı öğrenciye ikinci konaklama kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51002) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Aynı öğrenciye ikinci konaklama reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
BEGIN TRY
    EXEC yys.usp_CheckIn @student2,@c;
    THROW 51940, N'Bakımda yatağa giriş kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51005) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Bakımda yatağa giriş reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
SELECT @version=[Version] FROM yys.Room WHERE Id=@room;
BEGIN TRY
    EXEC yys.usp_Room @block,N'301',0,@room,@version;
    THROW 51940, N'Dolu odayı kapatma kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51002) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Dolu odayı kapatma reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
SELECT @version=[Version] FROM yys.Bed WHERE Id=@a;
BEGIN TRY
    EXEC yys.usp_Bed @room,N'01',0,@a,@version;
    THROW 51940, N'Dolu yatağı kapatma kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51002) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Dolu yatağı kapatma reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
BEGIN TRY
    EXEC yys.usp_TransferBed @old,@a;
    THROW 51940, N'Aynı yatağa geçiş kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51002) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Aynı yatağa geçiş reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
WAITFOR DELAY '00:00:00.025';
EXEC yys.usp_TransferBed @old,@b;
BEGIN TRY
    EXEC yys.usp_TransferBed @old,@a;
    THROW 51940, N'Eski yerleştirme ile yeniden geçiş kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51003) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Eski yerleştirme ile yeniden geçiş reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
IF NOT EXISTS (
    SELECT 1 FROM yys.Placement p JOIN yys.Placement x ON x.StayId=p.StayId AND x.StartAt=p.EndAt
    WHERE p.Id=@old AND x.BedId=@b AND x.EndAt IS NULL
) OR EXISTS (SELECT 1 FROM yys.Stay WHERE StudentId=@student2)
    THROW 51940,N'Geçiş sınırı veya başarısız girişte bütünlük hatası.',4;

-- İki salt okunur yordamın sonucunu ve eşleşmeyen bina filtresini denetle.
DECLARE @today date=CONVERT(date,yys.LocalNow());
DECLARE @free TABLE(BedId int,RoomId int,BlockId int,BlockCode nvarchar(12),RoomNumber nvarchar(12),
                    BedCode nvarchar(12),Label nvarchar(78),Enabled bit,[State] nvarchar(16),
                    PlacementId int,StayId int,StudentId int);
DECLARE @report TABLE(Bina nvarchar(12),Oda nvarchar(12),KalanOgrenci int);
INSERT @free EXEC yys.usp_Availability @missing;
INSERT @report EXEC yys.usp_Report @today,@missing;
IF EXISTS (SELECT 1 FROM @free) OR EXISTS (SELECT 1 FROM @report)
    THROW 51940,N'Olmayan bina sonuç döndürdü.',5;
INSERT @free EXEC yys.usp_Availability @block;
INSERT @report EXEC yys.usp_Report @today,@block;
IF (SELECT COUNT(*) FROM @free)<>1 OR NOT EXISTS (SELECT 1 FROM @free WHERE BedId=@a)
 OR (SELECT COUNT(*) FROM @report)<>1 OR NOT EXISTS (SELECT 1 FROM @report WHERE Bina=@tag AND Oda=N'301' AND KalanOgrenci=1)
    THROW 51940,N'Uygunluk veya gün sonu raporu beklenen sonucu vermedi.',6;
BEGIN TRY
    EXEC yys.usp_Availability @BlockId=N'geçersiz';
    THROW 51940, N'Sayısal olmayan bina kimliği kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (8114,245) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Sayısal olmayan bina kimliği reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
BEGIN TRY
    EXEC yys.usp_Report @AsOf=N'geçersiz';
    THROW 51940, N'Tarih olmayan rapor günü kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (8114,241) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Tarih olmayan rapor günü reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
PRINT N'DB02 • Açık konaklama 1, kullanılabilir yatak 1, odadaki öğrenci 1.';

-- HR01 • Personel ve görev tanımı, çakışma, bitişik aralık ve boş görev sayısı.
EXEC yys.usp_Staff @tag,N'Deniz Örnek';
EXEC yys.usp_Staff @other,N'Özgür Örnek';
EXEC yys.usp_Duty @tag;
DECLARE @staff int=(SELECT Id FROM yys.Staff WHERE Code=@tag),
        @freeStaff int=(SELECT Id FROM yys.Staff WHERE Code=@other),
        @duty int=(SELECT Id FROM yys.Duty WHERE [Name]=@tag);
BEGIN TRY
    EXEC yys.usp_Staff @tag,N'Aynı çalışan';
    THROW 51940, N'Yinelenen personel kodu kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (2627) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Yinelenen personel kodu reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
BEGIN TRY
    EXEC yys.usp_Duty @tag;
    THROW 51940, N'Yinelenen görev adı kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (2627) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Yinelenen görev adı reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
EXEC yys.usp_Assign @staff,@duty,'20260805 08:00','20260805 12:00';
BEGIN TRY
    EXEC yys.usp_Assign @staff,@duty,'20260805 11:59','20260805 14:00';
    THROW 51940, N'Çakışan vardiya kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51007) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Çakışan vardiya reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
EXEC yys.usp_Assign @staff,@duty,'20260805 12:00','20260805 16:00';
IF (SELECT COUNT(*) FROM yys.StaffDuty WHERE StaffId=@staff)<>2
 OR @freeStaff IS NULL OR EXISTS (SELECT 1 FROM yys.StaffDuty WHERE StaffId=@freeStaff)
    THROW 51940,N'Görev sayıları hatalı.',7;
SELECT N'HR01' AS Test,s.[Name] AS Personel,COUNT(sd.Id) AS Atama
FROM yys.Staff s LEFT JOIN yys.StaffDuty sd ON sd.StaffId=s.Id
WHERE s.Id IN (@staff,@freeStaff) GROUP BY s.Id,s.[Name] ORDER BY s.Id;

-- FIN01 • Para hareketleri, aynı isteğin tekrarı, makbuz iptali ve bakiye.
EXEC sys.sp_set_session_context @key=N'AccountId',@value=NULL;
INSERT yys.FeeType([Name]) VALUES(@tag);
DECLARE @fee int=SCOPE_IDENTITY(),@period date=DATEFROMPARTS(YEAR(@today),MONTH(@today),1);
DECLARE @due date=EOMONTH(@period), @key1 uniqueidentifier=NEWID(), @key2 uniqueidentifier=NEWID(), @key3 uniqueidentifier=NEWID();
EXEC yys.usp_Charge @stay,@fee,@period,@due,1000.00;
DECLARE @charge int=(SELECT Id FROM yys.Charge WHERE StayId=@stay AND FeeTypeId=@fee AND [Period]=@period);
BEGIN TRY
    EXEC yys.usp_Charge @stay,@fee,@period,@due,1000.00;
    THROW 51940, N'Aynı dönem ve türe ikinci tahakkuk kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51002) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Aynı dönem ve türe ikinci tahakkuk reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
EXEC yys.usp_Payment @charge,300.00,@key1;
DECLARE @receipt int=(SELECT Id FROM yys.Payment WHERE RequestKey=@key1);
EXEC yys.usp_Payment @charge,300.00,@key1;
IF NOT EXISTS (SELECT 1 FROM yys.Payment WHERE Id=@receipt AND RequestKey=@key1 AND Amount=300.00)
 OR (SELECT COUNT(*) FROM yys.Payment WHERE ChargeId=@charge)<>1
 OR (SELECT COUNT(*) FROM yys.AuditEvent WHERE Entity=N'Payment' AND RecordId=@receipt)<>1
    THROW 51940,N'Tekrar isteği makbuzu değiştirdi veya çoğalttı.',8;
BEGIN TRY
    EXEC yys.usp_Payment @charge,300.01,@key1;
    THROW 51940, N'İstek anahtarıyla farklı tutar kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51012) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'İstek anahtarıyla farklı tutar reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
BEGIN TRY
    EXEC yys.usp_Payment @charge,700.01,@key3;
    THROW 51940, N'Bakiyeyi bir kuruş aşan ödeme kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51008) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Bakiyeyi bir kuruş aşan ödeme reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
EXEC yys.usp_Payment @charge,200.00,@key2;
DECLARE @receipt2 int=(SELECT Id FROM yys.Payment WHERE RequestKey=@key2);
IF NOT EXISTS (SELECT 1 FROM yys.vBalances WHERE ChargeId=@charge AND Paid=500.00 AND Balance=500.00)
    THROW 51940,N'İki ödeme sonrasında 500 TL kalmadı.',9;
SELECT N'FIN01 • İki ödeme' AS Test,Amount,Paid,Balance FROM yys.vBalances WHERE ChargeId=@charge;
EXEC yys.usp_Reverse @receipt2,N'Yanlış tahsilat denemesi';
BEGIN TRY
    EXEC yys.usp_Reverse @receipt2,N'İkinci iptal';
    THROW 51940, N'Aynı makbuza ikinci iptal kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51002) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Aynı makbuza ikinci iptal reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
IF NOT EXISTS (SELECT 1 FROM yys.vBalances WHERE ChargeId=@charge AND Paid=300.00 AND Balance=700.00)
 OR (SELECT COUNT(*) FROM yys.Payment WHERE ChargeId=@charge)<>2
 OR (SELECT COUNT(*) FROM yys.PaymentReversal WHERE PaymentId=@receipt2)<>1
    THROW 51940,N'İptal sonrasında makbuzlar veya 700 TL bakiye korunmadı.',10;
SELECT N'FIN01 • İptal' AS Test,Amount,Paid,Balance FROM yys.vBalances WHERE ChargeId=@charge;

-- LV01 • Onaylı, bekleyen, silinmiş ve yeni taslak örnekleri.
DECLARE @from datetime2(3)=DATEADD(day,1,yys.LocalNow());
DECLARE @until datetime2(3)=DATEADD(day,3,@from), @partial datetime2(3)=DATEADD(day,1,@from);
EXEC yys.usp_Leave @stay,@from,@until,N'Ziyaret';
DECLARE @approved int=(SELECT Id FROM yys.LeaveRequest WHERE StayId=@stay AND Reason=N'Ziyaret');
SELECT @version=[Version] FROM yys.LeaveRequest WHERE Id=@approved;
EXEC yys.usp_Decide @approved,N'Bekliyor',@version;
BEGIN TRY
    EXEC yys.usp_Decide @approved,N'Onaylandı',@version;
    THROW 51940, N'Eski izin sürümü kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51003) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Eski izin sürümü reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
SELECT @version=[Version] FROM yys.LeaveRequest WHERE Id=@approved;
EXEC yys.usp_Decide @approved,N'Onaylandı',@version;
BEGIN TRY
    EXEC yys.usp_DeleteLeaveDraft @approved;
    THROW 51940, N'Onaylı izin silme kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51009) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Onaylı izin silme reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
BEGIN TRY
    EXEC yys.usp_Leave @stay,@partial,@until,N'Çakışma';
    THROW 51940,N'Çakışan taslak kabul edildi.',1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER()<>51028 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;
DECLARE @later datetime2(3)=DATEADD(day,1,@until),@far datetime2(3)=DATEADD(day,16,@until);
BEGIN TRY
    EXEC yys.usp_Leave @stay,@until,@far,N'Uzun izin';
    THROW 51940,N'Azami süre aşıldı.',1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER()<>51027 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;
EXEC yys.usp_Leave @stay,@until,@later,N'Etkinlik';
DECLARE @pending int=(SELECT Id FROM yys.LeaveRequest WHERE StayId=@stay AND Reason=N'Etkinlik');
SELECT @version=[Version] FROM yys.LeaveRequest WHERE Id=@pending;
EXEC yys.usp_Decide @pending,N'Bekliyor',@version;
SELECT @version=[Version] FROM yys.LeaveRequest WHERE Id=@pending;
BEGIN TRY
    EXEC yys.usp_Leave @stay,@until,@later,N'Bekleyen ile çakışma';
    THROW 51940, N'Bekleyen izinle çakışan taslak kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER()<>51028 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Çakışan izin taslağı reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
EXEC yys.usp_Leave @stay,@later,@far,N'Vazgeçilen başvuru';
DECLARE @draft int=(SELECT Id FROM yys.LeaveRequest WHERE StayId=@stay AND Reason=N'Vazgeçilen başvuru');
EXEC yys.usp_DeleteLeaveDraft @draft;
IF EXISTS (SELECT 1 FROM yys.LeaveRequest WHERE Id=@draft)
 OR NOT EXISTS (SELECT 1 FROM yys.AuditEvent WHERE Entity=N'LeaveRequest' AND RecordId=@draft AND [Action]=N'DELETE')
 OR NOT EXISTS (SELECT 1 FROM yys.LeaveRequest WHERE Id=@approved AND [Status]=N'Onaylandı')
 OR NOT EXISTS (SELECT 1 FROM yys.LeaveRequest WHERE Id=@pending AND [Status]=N'Bekliyor')
    THROW 51940,N'İzin geçmişi tutarsız.',11;
EXEC yys.usp_Leave @stay,@later,@far,N'Açık taslak';
EXEC yys.usp_Gate @stay,N'Çıkış';
IF NOT EXISTS (SELECT 1 FROM yys.vBeds WHERE StayId=@stay AND BedId=@b AND [State]=N'Dolu')
    THROW 51940,N'Geçici çıkışta yatak boşaldı.',12;
BEGIN TRY
    EXEC yys.usp_Gate @stay,N'Çıkış';
    THROW 51940, N'Peş peşe iki çıkış kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51013) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Peş peşe iki çıkış reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
WAITFOR DELAY '00:00:00.025';
EXEC yys.usp_Gate @stay,N'Giriş';
IF (SELECT COUNT(*) FROM yys.GateEvent WHERE StayId=@stay)<>2
    THROW 51940,N'Geçiş sayısı hatalı.',13;
PRINT N'LV01 • Onay korundu, bitişik başvuru bekliyor, taslak silindi, iki kapı hareketinde yatak korundu.';

-- OUT01 • İptal edilen izinler, borçlu çıkış ve yeni konaklama.
-- H02 • Hesabı ve izin sürümünü yalnız bu sınamanın ürettiği satırlarda değiştir.
DECLARE @advance date=DATEADD(month,2,@period);
EXEC yys.usp_Charge @stay,@fee,@advance,@advance,456.75;
DECLARE @stamp binary(32),@beforeExit int=(SELECT COUNT(*) FROM yys.AuditEvent);
EXEC sys.sp_set_session_context @key=N'AccountId',@value=@actor;
EXEC yys.usp_CheckOutPreview @stay,@stamp OUTPUT;
IF @stamp IS NULL THROW 51940,N'Önizleme sürümü üretilmedi.',18;
BEGIN TRY
    EXEC yys.usp_CheckOut @stay,1;
    THROW 51940,N'Önizlemesiz ayrılış kabul edildi.',19;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER()<>51003 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT N'H02 • Eksik önizleme 51003 ile reddedildi.';
END CATCH;
UPDATE yys.Account SET Enabled=0 WHERE Id=@actor;
BEGIN TRY
    EXEC yys.usp_CheckOut @stay,1,@stamp;
    THROW 51940,N'Askıdaki hesap ayrılışı tamamladı.',20;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER()<>51015 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT N'H02 • Onay anında askıdaki hesap 51015 ile reddedildi.';
END CATCH;
UPDATE yys.Account SET Enabled=1 WHERE Id=@actor;
BEGIN TRY
    EXEC yys.usp_CheckOut @stay,1,@stamp;
    THROW 51940,N'Etkinleştirme öncesi oturum ayrılışı tamamladı.',22;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER()<>51015 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;
SET @loginVersion=(SELECT [Version] FROM yys.Account WHERE Id=@actor);
EXEC sys.sp_set_session_context @key=N'AccountVersion',@value=@loginVersion;
BEGIN TRY
    EXEC yys.usp_CheckOut @stay,1,@stamp;
    THROW 51940,N'Yeni oturum eski hesap önizlemesini kullandı.',23;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER()<>51003 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT N'H02 • Önceki hesap sürümünün oturumu ve önizlemesi reddedildi.';
END CATCH;
EXEC yys.usp_CheckOutPreview @stay,@stamp OUTPUT;
-- Yalnız rowversion değişir. İzin kimliği, durum ve tarih aralığı korunur.
UPDATE yys.LeaveRequest SET [Status]=[Status] WHERE Id=@pending;
BEGIN TRY
    EXEC yys.usp_CheckOut @stay,1,@stamp;
    THROW 51940,N'Eski izin sürümü ile ayrılış kabul edildi.',21;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER()<>51003 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT N'H02 • Değişen izin sürümü 51003 ile reddedildi.';
END CATCH;
EXEC yys.usp_CheckOutPreview @stay,@stamp OUTPUT;
BEGIN TRY
    EXEC yys.usp_CheckOut @stay,0,@stamp;
    THROW 51940, N'Borcun onaylanmadığı ayrılma kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51006) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Borcun onaylanmadığı ayrılma reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
IF NOT EXISTS (SELECT 1 FROM yys.vBeds WHERE StayId=@stay AND BedId=@b AND [State]=N'Dolu')
 OR NOT EXISTS (SELECT 1 FROM yys.Stay WHERE Id=@stay AND EndAt IS NULL)
 OR (SELECT COUNT(*) FROM yys.AuditEvent)<>@beforeExit+2
 OR (SELECT COUNT(DISTINCT [Action]) FROM yys.AuditEvent WHERE Entity=N'Account' AND RecordId=@actor
     AND [Action] IN(N'Askıya alma',N'Etkinleştirme'))<>2
 OR EXISTS (SELECT 1 FROM yys.LeaveRequest WHERE StayId=@stay AND [Status]=N'İptal')
    THROW 51940,N'Reddedilen ayrılma veriyi değiştirdi.',14;
WAITFOR DELAY '00:00:00.025';
EXEC yys.usp_CheckOut @stay,1,@stamp;
IF NOT EXISTS (SELECT 1 FROM yys.vBalances WHERE StayId=@stay AND [Period]=@advance AND Balance=456.75)
    THROW 51940,N'Erken ayrılış ileri ay borcunu değiştirdi.',24;
PRINT N'BUG-19 ileri ay borcu onaylı ayrılıştan sonra korundu.';
IF NOT EXISTS (SELECT 1 FROM yys.AuditEvent WHERE Entity=N'Stay' AND RecordId=@stay AND [Action]=N'UPDATE' AND AccountId=@actor)
    THROW 51940,N'Ayrılış izi hesapla eşleşmiyor.',22;
EXEC sys.sp_set_session_context @key=N'AccountId',@value=NULL;
UPDATE yys.Account SET Enabled=0 WHERE Id=@actor;
IF NOT EXISTS (SELECT 1 FROM yys.vBeds WHERE BedId=@b AND [State]=N'Boş')
 OR NOT EXISTS (SELECT 1 FROM yys.Stay s JOIN yys.Placement p ON p.StayId=s.Id
               WHERE s.Id=@stay AND s.EndAt=p.EndAt AND p.BedId=@b)
 OR (SELECT COUNT(*) FROM yys.LeaveRequest WHERE StayId=@stay AND [Status]=N'İptal')<>3
 OR (SELECT COUNT(*) FROM yys.AuditEvent e JOIN yys.LeaveRequest l ON l.Id=e.RecordId
     WHERE l.StayId=@stay AND e.Entity=N'LeaveRequest' AND e.[Action] LIKE N'%→ İptal')<>3
    THROW 51940,N'Çıkışta kapanış veya otomatik izin iptalleri eksik.',15;
BEGIN TRY
    INSERT yys.Placement(StayId,BedId,StartAt) VALUES(@stay,@a,yys.LocalNow());
    THROW 51940, N'Kapanmış konaklamaya yeni yatak kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51004) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Kapanmış konaklamaya yeni yatak reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
BEGIN TRY
    EXEC yys.usp_Leave @stay,@from,@until,N'Kapalı dönem';
    THROW 51940, N'Kapalı konaklamaya izin kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51004) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Kapalı konaklamaya izin reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
DECLARE @next date=DATEADD(month,1,@period);
BEGIN TRY
    EXEC yys.usp_Charge @stay,@fee,@next,@next,1200.00;
    THROW 51940, N'Ayrılma ayından sonraki ücret kabul edildi.', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() NOT IN (51004) OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
    PRINT CONCAT(N'Ayrılma ayından sonraki ücret reddedildi. Hata ', ERROR_NUMBER());
END CATCH;
EXEC yys.usp_CheckIn @student,@b;
DECLARE @newStay int=(SELECT Id FROM yys.Stay WHERE StudentId=@student AND EndAt IS NULL);
IF @newStay IS NULL OR @newStay=@stay OR (SELECT COUNT(*) FROM yys.Stay WHERE StudentId=@student)<>2
 OR NOT EXISTS (SELECT 1 FROM yys.vBeds WHERE StayId=@newStay AND BedId=@b)
 OR NOT EXISTS (SELECT 1 FROM yys.vBalances WHERE StayId=@stay AND Balance=700.00)
 OR (SELECT COUNT(*) FROM yys.Charge WHERE StayId=@newStay)<>1
 OR NOT EXISTS (SELECT 1 FROM yys.Charge c JOIN yys.FeeType f ON f.Id=c.FeeTypeId
     JOIN yys.Stay s ON s.Id=c.StayId CROSS JOIN yys.ResidencePolicy p
     WHERE c.StayId=@newStay AND f.Name=N'Yurt' AND c.Amount=p.AdmissionFee
     AND c.DueDate=DATEADD(day,p.DueDays,CONVERT(date,s.StartAt))
     AND c.[Period]=DATEFROMPARTS(YEAR(s.StartAt),MONTH(s.StartAt),1))
    THROW 51940,N'Yeni konaklama ve geçmiş alacak ayrılmadı.',16;
SELECT N'OUT01' AS Test,@stay AS EskiKonaklama,@newStay AS YeniKonaklama,Balance AS EskiBorc
FROM yys.vBalances WHERE ChargeId=@charge;
IF @@TRANCOUNT<>0 OR XACT_STATE()<>0
    THROW 51940,N'Yordam sınamalarından sonra açık işlem var.',17;
PRINT N'Yordam örnekleri tamamlandı. Açık işlem yok.';
