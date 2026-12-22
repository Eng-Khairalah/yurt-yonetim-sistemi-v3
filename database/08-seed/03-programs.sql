-- İsteğe bağlı, yalnız boş program kataloğu olan yalıtılmış tanıtım hedefinde.
IF (DB_NAME() NOT LIKE N'YYS[_]V3[_]Demo[_]%' AND DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]%')
 OR NOT EXISTS(SELECT 1 FROM dbo.SeedVersion WHERE Id=1 AND [Profile]=N'Demo' AND ProvisionedAt IS NOT NULL)
 OR @@TRANCOUNT<>0 THROW 51982,N'Ayrı tanıtım veritabanı gerekli.',1;
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRY
 BEGIN TRANSACTION;
 DECLARE @lock int,@admin int,@student int,@user int,@now datetime2(3)=yys.LocalNow();
 EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
 IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
 IF EXISTS(SELECT 1 FROM yys.Program WITH(UPDLOCK,HOLDLOCK))
 BEGIN
  COMMIT;
  PRINT N'Mevcut programlar korundu.';
  RETURN;
 END;
 SELECT TOP(1) @admin=Id FROM yys.vActiveIdentity WHERE [Role]=N'Yönetici' ORDER BY Id;
 SELECT TOP(1) @student=a.StudentId,@user=a.Id FROM yys.vActiveIdentity a
 JOIN yys.vBeds b ON b.StudentId=a.StudentId ORDER BY a.Id DESC;
 IF @admin IS NULL OR @user IS NULL THROW 51982,N'Tanıtım hesapları gerekli.',2;
 DECLARE @events TABLE(Id int,Capacity int);
 INSERT yys.Program(AccountId,[Name],Organizer,[Description],Location,StartsAt,OpensAt,ClosesAt,Capacity,[Status],CreatedAt)
 OUTPUT inserted.Id,inserted.Capacity INTO @events
 SELECT @admin,n,o,d,l,DATEADD(day,eventDay,@now),DATEADD(day,firstDay,@now),DATEADD(day,lastDay,@now),seats,N'Yayında',DATEADD(day,-8,@now)
 FROM (VALUES
 (N'Kampüs fotoğraf yürüyüşü',N'Fotoğraf Topluluğu',N'Gün batımında kampüsü birlikte fotoğraflıyoruz. Telefonunuzu getirmeniz yeterli.',N'Kütüphane önü',10,-3,8,24),
 (N'Satrançta ilk hamle',N'Akıl Oyunları Kulübü',N'Bire bir oyun analizi ve açılış çalışması.',N'Etüt odası',7,-5,5,1),
 (N'Atıksız mutfak atölyesi',N'Yeşil Kampüs',N'Mevsim sebzeleriyle pratik tarifler hazırlayın.',N'Atölye mutfağı',18,3,14,16),
 (N'Öykü akşamı',N'Okuma Kulübü',N'Kısa öyküler ve çay eşliğinde söyleşi.',N'Ortak salon',2,-7,-1,36)
 ) e(n,o,d,l,eventDay,firstDay,lastDay,seats);
 INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action]) SELECT @admin,N'Program',Id,N'Yayınla' FROM @events;
 INSERT yys.ProgramApplication(ProgramId,StudentId,AccountId,AppliedAt,[Status],ChangedBy,ChangedAt,Reason)
 SELECT Id,@student,@user,DATEADD(day,-2,@now),N'Onaylandı',@admin,DATEADD(day,-1,@now),N'Tanıtım katılımı' FROM @events WHERE Capacity=1;
 INSERT yys.Notification(AccountId,StudentId,Topic,Message,CreatedAt)
 SELECT a.Id,a.StudentId,CONCAT(N'Program/',e.Id),CONCAT(N'Yeni program #',e.Id),@now
 FROM @events e CROSS JOIN yys.vActiveIdentity a WHERE EXISTS(SELECT 1 FROM yys.ProgramEligible(e.Id,a.StudentId));
 COMMIT;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 THROW;
END CATCH;
