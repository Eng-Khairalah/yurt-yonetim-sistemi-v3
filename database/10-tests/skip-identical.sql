-- M04 • Her koşum kendi altı kaydını ve oturum hesabını üretir.
IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]_%' OR NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE [class]=0 AND [name]=N'YYS.Project'
      AND CONVERT(nvarchar(128),[value])=N'yurt-v3:67ac3c4d:'+DB_NAME()
) THROW 51967,N'Proje sınama veritabanı gerekli.',1;
IF @@TRANCOUNT<>0 OR (@@OPTIONS & 2)<>0 OR SESSION_CONTEXT(N'AccountId') IS NOT NULL
    THROW 51967,N'Yeni bağlantı açın ve örtük işlemleri kapatın.',2;
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @tag nvarchar(12)=N'M04'+LEFT(REPLACE(CONVERT(nvarchar(36),NEWID()),N'-',N''),9);
DECLARE @first nvarchar(80)=@tag+N' Örnek', @next nvarchar(80)=@tag+N' örnek',
        @actor int,@before int,@missing int=-1;
INSERT yys.Staff(Code,[Name]) VALUES(@tag+N'X',N'Deneme Hesabı');
DECLARE @loginStaff int=SCOPE_IDENTITY();
INSERT yys.Account(StaffId,Username,PasswordHash,[Role])
VALUES(@loginStaff,@tag,CONVERT(nvarchar(36),NEWID()),N'Yönetici');
SET @actor=SCOPE_IDENTITY();
EXEC sys.sp_set_session_context @key=N'AccountId',@value=@actor;
DECLARE @loginVersion binary(8)=(SELECT [Version] FROM yys.Account WHERE Id=@actor);
EXEC sys.sp_set_session_context @key=N'AccountVersion',@value=@loginVersion;
EXECUTE AS USER=N'YysApp';

EXEC yys.usp_Student @tag,N'Çağrı',N'Örnek','20040229',NULL;
EXEC yys.usp_Block @tag,@first;
REVERT;
DECLARE @block int=(SELECT Id FROM yys.[Block] WHERE Code=@tag);
EXECUTE AS USER=N'YysApp';
EXEC yys.usp_Room @block,N'K1',1;
REVERT;
DECLARE @room int=(SELECT Id FROM yys.Room WHERE BlockId=@block AND [Number]=N'K1');
EXECUTE AS USER=N'YysApp';
EXEC yys.usp_Bed @room,N'B1',1;
EXEC yys.usp_Staff @tag,@first;
EXEC yys.usp_Duty @first;
REVERT;

DECLARE @student int,@bed int,@staff int,@duty int,
        @vs binary(8),@vb binary(8),@vr binary(8),@vy binary(8),@vp binary(8),@vg binary(8);
SELECT @student=Id,@vs=[Version] FROM yys.Student WHERE [Number]=@tag;
SELECT @vb=[Version] FROM yys.[Block] WHERE Id=@block;
SELECT @vr=[Version] FROM yys.Room WHERE Id=@room;
SELECT @bed=Id,@vy=[Version] FROM yys.Bed WHERE RoomId=@room AND Code=N'B1';
SELECT @staff=Id,@vp=[Version] FROM yys.Staff WHERE Code=@tag;
SELECT @duty=Id,@vg=[Version] FROM yys.Duty WHERE [Name]=@first;
DECLARE @records TABLE(Entity sysname PRIMARY KEY,RecordId int NOT NULL,InitialVersion binary(8) NOT NULL);
INSERT @records VALUES(N'Student',@student,@vs),(N'Block',@block,@vb),(N'Room',@room,@vr),
                      (N'Bed',@bed,@vy),(N'Staff',@staff,@vp),(N'Duty',@duty,@vg);
SET @before=(SELECT COUNT(*) FROM yys.AuditEvent WHERE AccountId=@actor);
DECLARE @notifications bigint=(SELECT COUNT_BIG(*) FROM yys.Notification);
IF @before<>6 THROW 51967,N'Altı ekleme işlemi izlenemedi.',3;

-- Değerler aynı. NULL telefon dahil tek satıra yazılmamalı.
EXECUTE AS USER=N'YysApp';
EXEC yys.usp_Student @tag,N'Çağrı',N'Örnek','20040229',NULL,@student,@vs;
EXEC yys.usp_Block @tag,@first,@block,@vb;
EXEC yys.usp_Room @block,N'K1',1,@room,@vr;
EXEC yys.usp_Bed @room,N'B1',1,@bed,@vy;
EXEC yys.usp_Staff @tag,@first,@staff,@vp;
EXEC yys.usp_Duty @first,@duty,@vg;
REVERT;
IF NOT EXISTS(SELECT 1 FROM yys.Student WHERE Id=@student AND Phone IS NULL AND [Version]=@vs)
 OR NOT EXISTS(SELECT 1 FROM yys.[Block] WHERE Id=@block AND [Version]=@vb)
 OR NOT EXISTS(SELECT 1 FROM yys.Room WHERE Id=@room AND [Version]=@vr)
 OR NOT EXISTS(SELECT 1 FROM yys.Bed WHERE Id=@bed AND [Version]=@vy)
 OR NOT EXISTS(SELECT 1 FROM yys.Staff WHERE Id=@staff AND [Version]=@vp)
 OR NOT EXISTS(SELECT 1 FROM yys.Duty WHERE Id=@duty AND [Version]=@vg)
 OR (SELECT COUNT(*) FROM yys.AuditEvent WHERE AccountId=@actor)<>@before
 OR (SELECT COUNT_BIG(*) FROM yys.Notification)<>@notifications
    THROW 51967,N'Özdeş kayıt sürümü veya işlem izi değişti.',4;

-- Eşitlik denetimi, yetki ve kayıt varlığı kontrollerini aşamaz.
UPDATE yys.Account SET Enabled=0 WHERE Id=@actor;
EXECUTE AS USER=N'YysApp';
BEGIN TRY
    EXEC yys.usp_Block @tag,@first,@block,@vb;
    THROW 51967,N'Pasif hesap özdeş güncelleme yapabildi.',5;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51015 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;
REVERT;
UPDATE yys.Account SET Enabled=1 WHERE Id=@actor;
-- Etkinleştirme eski oturumu yeniden yetkili kılmamalı.
EXECUTE AS USER=N'YysApp';
BEGIN TRY
    EXEC yys.usp_Block @tag,@first,@block,@vb;
    THROW 51967,N'Eski oturum özdeş düzenlemeye erişti.',25;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51015 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;
REVERT;
SET @loginVersion=(SELECT [Version] FROM yys.Account WHERE Id=@actor);
EXEC sys.sp_set_session_context @key=N'AccountVersion',@value=@loginVersion;
EXECUTE AS USER=N'YysApp';
BEGIN TRY
    EXEC yys.usp_Duty @first,@missing,@vg;
    THROW 51967,N'Olmayan görev değiştirilebildi.',6;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51001 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;
BEGIN TRY
    EXEC yys.usp_Student @tag,N'Çağrı',N'Örnek','20040229',NULL,@student,NULL;
    THROW 51967,N'Sürümsüz özdeş öğrenci kabul edildi.',7;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51003 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;

-- BUG-05. Reddedilen telefon işlemi açık bırakmamalı veya sürümü değiştirmemeli.
BEGIN TRY
    EXEC yys.usp_Student @tag,N'Çağrı',N'Örnek','20040229',N'000',@student,@vs;
    THROW 51967,N'Geçersiz telefon kabul edildi.',26;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51004 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;

-- Gerçek değişiklikler. NULL → değer, harf boyutu ve etkinlik değişimleri.
EXEC yys.usp_Student @tag,N'Çağrı',N'Örnek','20040229',N'05550000000',@student,@vs;
EXEC yys.usp_Block @tag,@next,@block,@vb;
EXEC yys.usp_Room @block,N'k1',1,@room,@vr;
EXEC yys.usp_Bed @room,N'B1',0,@bed,@vy;
EXEC yys.usp_Staff @tag,@next,@staff,@vp;
EXEC yys.usp_Duty @next,@duty,@vg;
REVERT;
DECLARE @updated TABLE(Entity sysname PRIMARY KEY,RecordId int NOT NULL,NewVersion binary(8) NOT NULL);
INSERT @updated
SELECT N'Student',Id,[Version] FROM yys.Student WHERE Id=@student AND Phone=N'05550000000'
UNION ALL SELECT N'Block',Id,[Version] FROM yys.[Block] WHERE Id=@block AND [Name] COLLATE Latin1_General_100_BIN2=@next
UNION ALL SELECT N'Room',Id,[Version] FROM yys.Room WHERE Id=@room AND [Number] COLLATE Latin1_General_100_BIN2=N'k1'
UNION ALL SELECT N'Bed',Id,[Version] FROM yys.Bed WHERE Id=@bed AND Enabled=0
UNION ALL SELECT N'Staff',Id,[Version] FROM yys.Staff WHERE Id=@staff AND [Name] COLLATE Latin1_General_100_BIN2=@next
UNION ALL SELECT N'Duty',Id,[Version] FROM yys.Duty WHERE Id=@duty AND [Name] COLLATE Latin1_General_100_BIN2=@next;
IF (SELECT COUNT(*) FROM @updated)<>6 OR EXISTS(
    SELECT 1 FROM @records r JOIN @updated u ON u.Entity=r.Entity AND u.RecordId=r.RecordId
    WHERE r.InitialVersion=u.NewVersion OR
      (SELECT COUNT(*) FROM yys.AuditEvent e WHERE e.Entity=r.Entity AND e.RecordId=r.RecordId
           AND e.[Action]=N'UPDATE' AND e.AccountId=@actor)<>1
) THROW 51967,N'Gerçek güncellemeler ve izler doğrulanamadı.',8;

-- Şimdiki değerle aynı olan istekler bile eski sürümle reddedilir.
EXECUTE AS USER=N'YysApp';
BEGIN TRY
    EXEC yys.usp_Student @tag,N'Çağrı',N'Örnek','20040229',N'05550000000',@student,@vs;
    THROW 51967,N'Eski Student sürümü kabul edildi.',9;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51003 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;
BEGIN TRY
    EXEC yys.usp_Block @tag,@next,@block,@vb;
    THROW 51967,N'Eski Block sürümü kabul edildi.',10;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51003 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;
BEGIN TRY
    EXEC yys.usp_Room @block,N'k1',1,@room,@vr;
    THROW 51967,N'Eski Room sürümü kabul edildi.',11;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51003 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;
BEGIN TRY
    EXEC yys.usp_Bed @room,N'B1',0,@bed,@vy;
    THROW 51967,N'Eski Bed sürümü kabul edildi.',12;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51003 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;
BEGIN TRY
    EXEC yys.usp_Staff @tag,@next,@staff,@vp;
    THROW 51967,N'Eski Staff sürümü kabul edildi.',13;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51003 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;
BEGIN TRY
    EXEC yys.usp_Duty @next,@duty,@vg;
    THROW 51967,N'Eski Duty sürümü kabul edildi.',14;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51003 OR XACT_STATE()<>0 OR @@TRANCOUNT<>0 THROW;
END CATCH;
REVERT;

-- Telefonu kaldır ve NULL kaydını yeniden kaydet.
SET @vs=(SELECT NewVersion FROM @updated WHERE Entity=N'Student');
EXECUTE AS USER=N'YysApp';
EXEC yys.usp_Student @tag,N'Çağrı',N'Örnek','20040229',NULL,@student,@vs;
REVERT;
DECLARE @cleared binary(8)=(SELECT [Version] FROM yys.Student WHERE Id=@student AND Phone IS NULL);
IF @cleared IS NULL OR @cleared=@vs THROW 51967,N'Telefon silinmedi.',15;
EXECUTE AS USER=N'YysApp';
EXEC yys.usp_Student @tag,N'Çağrı',N'Örnek','20040229',NULL,@student,@cleared;
REVERT;
-- SELECT alt sorguları kendi deyim işlemini başlatmadan önce çağrının durumunu ölç.
IF @@TRANCOUNT<>0 OR XACT_STATE()<>0
    THROW 51967,N'Özdeş kayıttan sonra işlem açık kaldı.',17;
IF NOT EXISTS(SELECT 1 FROM yys.Student WHERE Id=@student AND Phone IS NULL AND [Version]=@cleared)
 OR (SELECT COUNT(*) FROM yys.AuditEvent WHERE AccountId=@actor AND [Action]=N'UPDATE')<>7
 OR (SELECT COUNT(*) FROM yys.AuditEvent WHERE AccountId=@actor AND Entity<>N'Account')<>@before+7
 OR (SELECT COUNT(*) FROM yys.AuditEvent WHERE AccountId=@actor AND Entity=N'Account')<>2
 OR (SELECT COUNT(DISTINCT [Action]) FROM yys.AuditEvent WHERE AccountId=@actor
       AND Entity=N'Account' AND RecordId=@actor AND [Action] IN(N'Askıya alma',N'Etkinleştirme'))<>2
 OR (SELECT COUNT_BIG(*) FROM yys.Notification)<>@notifications
    THROW 51967,N'NULL değişikliği sonrası sürüm veya işlem izi hatalı.',16;
EXEC sys.sp_set_session_context @key=N'AccountId',@value=NULL;
UPDATE yys.Account SET Enabled=0 WHERE Id=@actor;
PRINT N'M04 • Altı düzenleyici, yedi özdeş kayıt, yedi gerçek güncelleme, altı eski sürüm reddi. Açık işlem yok.';
