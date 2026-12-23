-- M05 • Kurgusal tahakkuk ve izinlerle zaman sınırlarını sınar.
IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]_%' OR NOT EXISTS (
    SELECT 1 FROM sys.extended_properties WHERE [class]=0 AND [name]=N'YYS.Project'
      AND CONVERT(nvarchar(128),[value])=N'yurt-v3:67ac3c4d:'+DB_NAME()
) THROW 51968,N'Yalnız proje sınama veritabanı kullanılabilir.',2;
IF @@TRANCOUNT<>0 OR (@@OPTIONS & 2)<>0 OR SESSION_CONTEXT(N'AccountId') IS NOT NULL
    THROW 51968,N'Yeni bağlantı açın ve örtük işlemleri kapatın.',3;
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @tag nvarchar(12)=N'M05'+LEFT(REPLACE(CONVERT(nvarchar(36),NEWID()),N'-',N''),9);
DECLARE @today date=yys.LocalNow();
DECLARE @period date=DATEADD(day,1,EOMONTH(@today,-2));
DECLARE @day datetime2(3)=DATEADD(day,-1,CONVERT(datetime2(3),@today));
DECLARE @end datetime2(3)=DATEADD(day,2,@day);
INSERT yys.Staff(Code,[Name]) VALUES(@tag,N'Rapor Denemesi');
DECLARE @staff int=SCOPE_IDENTITY();
INSERT yys.Account(StaffId,Username,PasswordHash,[Role])
VALUES(@staff,@tag,CONVERT(nvarchar(36),NEWID()),N'Yönetici');
DECLARE @actor int=SCOPE_IDENTITY();
EXEC sys.sp_set_session_context @key=N'AccountId',@value=@actor;
DECLARE @loginVersion binary(8)=(SELECT [Version] FROM yys.Account WHERE Id=@actor);
EXEC sys.sp_set_session_context @key=N'AccountVersion',@value=@loginVersion;
INSERT yys.[Block](Code,[Name]) VALUES(@tag,N'Tarih Denemesi');
DECLARE @block int=SCOPE_IDENTITY();
INSERT yys.Room(BlockId,[Number]) VALUES(@block,N'101');
DECLARE @room int=SCOPE_IDENTITY();
INSERT yys.Bed(RoomId,Code) VALUES(@room,N'01');
DECLARE @bed int=SCOPE_IDENTITY();
INSERT yys.Student([Number],FirstName,LastName,BirthDate) VALUES(@tag,N'Tarih',N'Deneme','20010101');
DECLARE @student int=SCOPE_IDENTITY();
INSERT yys.Stay(StudentId,StartAt) VALUES(@student,@period);
DECLARE @stay int=SCOPE_IDENTITY();
INSERT yys.Placement(StayId,BedId,StartAt) VALUES(@stay,@bed,@period);
INSERT yys.FeeType([Name]) VALUES(@tag);
DECLARE @fee int=SCOPE_IDENTITY();

-- Q07. Bugün düzenlenen geçmiş dönem tahakkuku dünkü gecikmiş borçlar arasında bulunamaz.
EXEC yys.usp_Charge @stay,@fee,@period,@period,1000;
DECLARE @charge int=(SELECT Id FROM yys.Charge WHERE StayId=@stay);
DECLARE @issued datetime2(3)=(SELECT IssuedAt FROM yys.Charge WHERE Id=@charge);
DECLARE @midnight datetime2(3)=CONVERT(date,@issued);
IF @issued IS NULL OR @issued<@today OR @period>=@day
 OR EXISTS(SELECT 1 FROM yys.ChargeBalancesBefore(@midnight) WHERE ChargeId=@charge)
 OR EXISTS(SELECT 1 FROM yys.ChargeBalancesBefore(@issued) WHERE ChargeId=@charge)
 OR NOT EXISTS(SELECT 1 FROM yys.ChargeBalancesBefore(DATEADD(millisecond,1,@issued))
               WHERE ChargeId=@charge AND Balance=1000 AND DueDate<@midnight)
    THROW 51968,N'Q07 geç düzenlenen tahakkuk sınırı hatalı.',4;
WAITFOR DELAY '00:00:00.025';
INSERT yys.Payment(ChargeId,Amount,RequestKey) VALUES(@charge,300,NEWID());
DECLARE @receipt int=SCOPE_IDENTITY();
DECLARE @paid datetime2(3)=(SELECT PaidAt FROM yys.Payment WHERE Id=@receipt);
WAITFOR DELAY '00:00:00.025';
EXEC yys.usp_Reverse @receipt,N'Zaman aralığı denemesi';
DECLARE @reversed datetime2(3)=(SELECT ReversedAt FROM yys.PaymentReversal WHERE PaymentId=@receipt);
IF NOT EXISTS(SELECT 1 FROM yys.ChargeBalancesBefore(@paid) WHERE ChargeId=@charge AND Balance=1000)
 OR NOT EXISTS(SELECT 1 FROM yys.ChargeBalancesBefore(@reversed) WHERE ChargeId=@charge AND Balance=700)
 OR NOT EXISTS(SELECT 1 FROM yys.ChargeBalancesBefore(DATEADD(millisecond,1,@reversed))
               WHERE ChargeId=@charge AND Balance=1000)
    THROW 51968,N'Q07 makbuz veya ters kayıt zaman sınırı hatalı.',5;
PRINT N'M05 Q07 • Dünkü borç yok. Düzenleme, tahsilat ve iptal sonrasında sırasıyla 1.000, 700 ve 1.000 TL.';

-- Q09. Taslak silme geçmişteki başvuru ve silme denetim izlerini korur.
INSERT yys.LeaveRequest(StayId,StartAt,EndAt,Reason) VALUES(@stay,@day,@end,N'Silinir');
DECLARE @draft int=SCOPE_IDENTITY();
EXEC yys.usp_DeleteLeaveDraft @draft;
IF EXISTS(SELECT 1 FROM yys.LeaveRequest WHERE Id=@draft)
 OR EXISTS(SELECT 1 FROM yys.LeaveStatusHistory WHERE LeaveRequestId=@draft)
 OR (SELECT COUNT(*) FROM yys.AuditEvent WHERE Entity=N'LeaveRequest' AND RecordId=@draft
     AND AccountId=@actor AND [Action] IN(N'INSERT',N'DELETE'))<>2
    THROW 51968,N'Taslak silinmedi veya denetim izi kayboldu.',6;

INSERT yys.LeaveRequest(StayId,StartAt,EndAt,Reason)
VALUES(@stay,@day,@end,N'Elle iptal'),(@stay,@end,DATEADD(day,1,@end),N'Ayrılışta iptal');
DECLARE @first int=(SELECT Id FROM yys.LeaveRequest WHERE StayId=@stay AND Reason=N'Elle iptal');
DECLARE @second int=(SELECT Id FROM yys.LeaveRequest WHERE StayId=@stay AND Reason=N'Ayrılışta iptal');
UPDATE yys.LeaveRequest SET [Status]=N'Bekliyor' WHERE StayId=@stay;
UPDATE yys.LeaveRequest SET [Status]=[Status] WHERE StayId=@stay;
IF (SELECT COUNT(*) FROM yys.LeaveStatusHistory WHERE LeaveRequestId IN(@first,@second))<>4
    THROW 51968,N'Çoklu işlem veya değişmeyen izin fazladan geçmiş üretti.',7;
WAITFOR DELAY '00:00:00.025';
UPDATE yys.LeaveRequest SET [Status]=N'Onaylandı' WHERE Id=@first;
DECLARE @at datetime2(3)=(SELECT ChangedAt FROM yys.LeaveStatusHistory
    WHERE LeaveRequestId=@first AND [Status]=N'Onaylandı');
WAITFOR DELAY '00:00:00.025';
UPDATE yys.LeaveRequest SET [Status]=N'İptal' WHERE Id=@first;
DECLARE @cancelled datetime2(3)=(SELECT ChangedAt FROM yys.LeaveStatusHistory
    WHERE LeaveRequestId=@first AND [Status]=N'İptal');
IF NOT EXISTS(SELECT 1 FROM yys.LeaveDecisionsAt(DATEADD(millisecond,-1,@at))
               WHERE LeaveRequestId=@first AND [Status]=N'Bekliyor')
 OR NOT EXISTS(SELECT 1 FROM yys.LeaveDecisionsAt(@at)
               WHERE LeaveRequestId=@first AND [Status]=N'Onaylandı' AND StartAt<=@at AND EndAt>@at)
 OR NOT EXISTS(SELECT 1 FROM yys.LeaveDecisionsAt(@cancelled)
               WHERE LeaveRequestId=@first AND [Status]=N'İptal')
    THROW 51968,N'Q09 sonradan iptal edilen iznin geçmiş durumu hatalı.',8;

UPDATE yys.LeaveRequest SET [Status]=N'Onaylandı' WHERE Id=@second;
DECLARE @approved datetime2(3)=(SELECT ChangedAt FROM yys.LeaveStatusHistory
    WHERE LeaveRequestId=@second AND [Status]=N'Onaylandı');
BEGIN TRANSACTION;
UPDATE yys.LeaveRequest SET [Status]=N'İptal' WHERE Id=@second;
ROLLBACK;
IF EXISTS(SELECT 1 FROM yys.LeaveStatusHistory WHERE LeaveRequestId=@second AND [Status]=N'İptal')
    THROW 51968,N'Geri alınan karar geçmişte kaldı.',9;
WAITFOR DELAY '00:00:00.025';
DECLARE @stamp binary(32);
EXEC yys.usp_CheckOutPreview @stay,@stamp OUTPUT;
EXEC yys.usp_CheckOut @stay,1,@stamp;
IF @@TRANCOUNT<>0 OR XACT_STATE()<>0 THROW 51968,N'Ayrılış işlemi açık kaldı.',11;
DECLARE @exit datetime2(3)=(SELECT EndAt FROM yys.Stay WHERE Id=@stay);
IF @exit IS NULL
 OR NOT EXISTS(SELECT 1 FROM yys.LeaveDecisionsAt(@approved)
               WHERE LeaveRequestId=@second AND [Status]=N'Onaylandı' AND @approved<@exit)
 OR NOT EXISTS(SELECT 1 FROM yys.LeaveStatusHistory WHERE LeaveRequestId=@second
               AND [Status]=N'İptal' AND Origin=N'Ayrılış' AND ChangedAt>=@exit AND AccountId=@actor)
 OR (SELECT COUNT(*) FROM yys.LeaveStatusHistory WHERE LeaveRequestId IN(@first,@second))<>8
 OR NOT EXISTS(SELECT 1 FROM yys.LeaveDecisionsAt(@at)
               WHERE LeaveRequestId=@first AND [Status]=N'Onaylandı')
    THROW 51968,N'Q09 ayrılış iptali veya önceki kararlar hatalı.',10;
EXEC sys.sp_set_session_context @key=N'AccountId',@value=NULL;
UPDATE yys.Account SET Enabled=0 WHERE Id=@actor;
PRINT N'M05 Q09 • Elle iptal, işlem geri alma ve ayrılış sonrası eski onaylar doğrulandı.';
