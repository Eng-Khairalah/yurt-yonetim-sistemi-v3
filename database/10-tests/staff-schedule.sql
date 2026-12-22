IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]%' THROW 51900,N'Yalıtılmış test gerekli.',1;
SET NOCOUNT ON;
DECLARE @actor int,@v binary(8),@s int,@d int,@b int,@first int,@stamp binary(8),
 @tag nvarchar(20)=LEFT(CONVERT(nvarchar(36),NEWID()),18);
SELECT TOP(1) @actor=Id,@v=[Version] FROM yys.Account WHERE Enabled=1 AND [Role]=N'Yönetici';
SELECT TOP(1) @d=Id FROM yys.Duty;
SELECT TOP(1) @b=Id FROM yys.[Block];
IF @actor IS NULL OR @d IS NULL OR @b IS NULL THROW 51900,N'Örnek profil gerekli.',1;
EXEC sys.sp_set_session_context N'AccountId',@actor;
INSERT yys.Staff(Code,[Name]) VALUES(@tag,N'Vardiya Denemesi');
SET @s=SCOPE_IDENTITY();
BEGIN TRY
 EXEC yys.usp_Assign @s,@d,'20990101','20990102',@b;
 THROW 51900,N'Sürümsüz oturum kabul edildi.',1;
END TRY
BEGIN CATCH
 IF ERROR_NUMBER()<>51015 THROW;
END CATCH;
EXEC sys.sp_set_session_context N'AccountVersion',@v;
EXEC yys.usp_Assign @s,@d,'20990101','20990102',@b;
SELECT @first=Id,@stamp=[Version] FROM yys.StaffDuty WHERE StaffId=@s;
EXEC yys.usp_Assign @s,@d,'20990102','20990103',@b;
BEGIN TRY
 EXEC yys.usp_Assign @s,@d,'20990101','20990103',@b,@first,@stamp,N'Çakışan öneri';
 THROW 51900,N'Çakışma kabul edildi.',1;
END TRY
BEGIN CATCH
 IF ERROR_NUMBER()<>51007 OR @@TRANCOUNT<>0 THROW;
END CATCH;
IF NOT EXISTS(SELECT 1 FROM yys.StaffDuty WHERE Id=@first AND [Version]=@stamp AND CancelledAt IS NULL)
 THROW 51900,N'İlk atama geri alınamadı.',1;
EXEC yys.usp_Assign @s,@d,'20990101','20990101 12:00',@b,@first,@stamp,N'Kısaltma';
BEGIN TRY
 EXEC yys.usp_Assign @Id=@first,@Version=@stamp,@Cancel=1,@Reason=N'Eski sürüm';
 THROW 51900,N'Eski sürüm kabul edildi.',1;
END TRY
BEGIN CATCH
 IF ERROR_NUMBER()<>51003 THROW;
END CATCH;
DECLARE @replacement int;
SELECT @replacement=Id,@stamp=[Version] FROM yys.StaffDuty WHERE PreviousId=@first AND BlockId=@b;
EXEC yys.usp_Assign @Id=@replacement,@Version=@stamp,@Cancel=1,@Reason=N'İptal';
EXEC yys.usp_Assign @s,@d,'20990101','20990102',@b;
IF (SELECT COUNT(*) FROM yys.StaffDuty WHERE StaffId=@s AND CancelledBy=@actor)<>2
 OR (SELECT COUNT(*) FROM yys.AuditEvent WHERE Entity=N'StaffDuty' AND RecordId IN(@first,@replacement) AND [Action]=N'CANCEL')<>2
 OR EXISTS(SELECT 1 FROM yys.Account WHERE StaffId=@s)
 THROW 51900,N'Görev geçmişi veya hesap bağı yanlış.',1;
PRINT N'Vardiya geçmişi, çakışma, iptal, yeniden atama ve yetki doğrulandı.';
