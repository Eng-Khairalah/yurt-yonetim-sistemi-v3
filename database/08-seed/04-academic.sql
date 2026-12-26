-- Sadece Academic.ps1 ile yeni kurulan sentetik tanıtım hedefi.
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Demo[_]Academic%'
 OR NOT EXISTS(SELECT 1 FROM dbo.SeedVersion WHERE Id=1 AND [Profile]=N'Demo' AND ProvisionedAt IS NOT NULL)
 OR @@TRANCOUNT<>0 OR EXISTS(SELECT 1 FROM yys.ServiceTicket) OR EXISTS(SELECT 1 FROM yys.InternetAccess)
 OR EXISTS(SELECT 1 FROM yys.Staff WHERE Code IN ('AKD01','AKD02'))
 OR (SELECT COUNT(*) FROM yys.Program)<>4 OR (SELECT COUNT(*) FROM yys.vActiveIdentity)<>5
 THROW 51982,N'Yeni bir akademik gösterim hedefi gerekli.',1;

DECLARE @actor int,@v binary(8),@event int,@duty int,@block int,@staff int,
 @now datetime2(3)=yys.LocalNow(),@day datetime2(3),@last datetime2(3),@start datetime2(3),@finish datetime2(3);
SELECT @actor=Id,@v=[Version] FROM yys.vActiveIdentity WHERE [Role]=N'Yönetici';
SELECT @event=Id FROM yys.Program WHERE [Name]=N'Kampüs fotoğraf yürüyüşü';
SELECT @duty=Id FROM yys.Duty WHERE [Name]=N'Resepsiyon';
IF @actor IS NULL OR @event IS NULL OR @duty IS NULL
 OR (SELECT COUNT(DISTINCT BlockId) FROM yys.vActiveIdentity WHERE [Role]=N'Bina Müdürü')<>2
 OR (SELECT COUNT(DISTINCT a.StudentId) FROM yys.vActiveIdentity a JOIN yys.vBeds b ON b.StudentId=a.StudentId)<>2
 THROW 51982,N'Gösterim önkoşulları sağlanmadı.',2;

EXEC sys.sp_set_session_context N'AccountId',@actor;
EXEC sys.sp_set_session_context N'AccountVersion',@v;
SET @day=CONVERT(date,@now);
SET @last=DATEADD(year,1,@day);
SET @start=DATEADD(hour,34,@day);
SET @finish=DATEADD(hour,4,@start);
INSERT yys.Staff(Code,[Name]) VALUES('AKD01',N'Deniz Aras'),('AKD02',N'Ekin Kaya');
DECLARE @i int=1;
WHILE @i<=2
BEGIN
 SELECT @block=CASE WHEN @i=1 THEN MIN(BlockId) ELSE MAX(BlockId) END FROM yys.vActiveIdentity WHERE [Role]=N'Bina Müdürü';
 SELECT @staff=Id FROM yys.Staff WHERE Code=IIF(@i=1,'AKD01','AKD02');
 EXEC yys.usp_Assign @StaffId=@staff,@DutyId=@duty,@StartAt=@day,@EndAt=@last,@BlockId=@block;
 EXEC yys.usp_Assign @StaffId=@staff,@DutyId=@duty,@StartAt=@start,@EndAt=@finish,@BlockId=@block,@Shift=1;
 SET @i+=1;
END;

SELECT TOP(1) @actor=Id,@v=[Version] FROM yys.vActiveIdentity WHERE [Role]=N'Öğrenci' ORDER BY Id;
EXEC sys.sp_set_session_context N'AccountId',@actor;
EXEC sys.sp_set_session_context N'AccountVersion',@v;
EXEC yys.usp_Ticket @Kind=N'Öneri',@Category=N'Konaklama',@Subject=N'Etüt odasında ek aydınlatma',
 @Body=N'Akşam çalışma saatlerinde pencere tarafındaki masalara okuma lambası eklenebilir mi?',@Share=1;
EXEC yys.usp_Internet @Status=N'Bekliyor',@TermsVersion=N'demo-1';
EXEC yys.usp_ProgramApply @ProgramId=@event,@Action=N'Başvur';

SELECT TOP(1) @actor=Id,@v=[Version] FROM yys.vActiveIdentity WHERE [Role]=N'Öğrenci' ORDER BY Id DESC;
EXEC sys.sp_set_session_context N'AccountId',@actor;
EXEC sys.sp_set_session_context N'AccountVersion',@v;
EXEC yys.usp_Ticket @Kind=N'Şikâyet',@Category=N'Temizlik',@Subject=N'Ortak mutfak temizlik çizelgesi',
 @Body=N'Ortak mutfaktaki haftalık çizelge güncel değil. Güncel saatleri paylaşabilir misiniz?';
EXEC sys.sp_set_session_context N'AccountId',NULL;
EXEC sys.sp_set_session_context N'AccountVersion',NULL;
