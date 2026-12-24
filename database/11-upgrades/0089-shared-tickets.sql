ALTER TABLE yys.ServiceTicket ADD SharedBlockId int NULL;
GO
ALTER TABLE yys.ServiceTicket WITH CHECK ADD
 CONSTRAINT FK_ServiceTicket_SharedBlock FOREIGN KEY(SharedBlockId) REFERENCES yys.[Block](Id),
 CONSTRAINT CK_ServiceTicket_Privacy CHECK(SharedBlockId IS NULL OR Category IN(N'Konaklama',N'İnternet',N'Temizlik',N'Diğer'));
GO
CREATE OR ALTER PROCEDURE yys.usp_Tickets @Page int
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @actor int,@role nvarchar(16),@student int;
 SELECT @actor=Id,@role=[Role],@student=StudentId FROM yys.ActiveSession() WHERE [Role] IN(N'Yönetici',N'Öğrenci');
 IF @actor IS NULL THROW 51015,N'Başvuru erişimi yok.',1;
 SELECT t.Id,t.SharedBlockId,t.Kind,t.Category,t.Subject,t.Body,t.CreatedAt,t.[Status],t.[Version],
   CONCAT(s.FirstName,N' ',s.LastName) AS StudentName,COUNT(*) OVER() AS Total
 INTO #Tickets FROM yys.ServiceTicket t JOIN yys.Stay st ON st.Id=t.StayId
 JOIN yys.Student s ON s.Id=st.StudentId
 WHERE @role=N'Yönetici' OR st.StudentId=@student
 ORDER BY t.Id DESC OFFSET (CONVERT(bigint,@Page)-1)*10 ROWS FETCH NEXT 10 ROWS ONLY;
 SELECT * FROM #Tickets ORDER BY Id DESC;
 SELECT r.ServiceTicketId,r.Body,r.[Status],r.CreatedAt FROM yys.TicketReply r
 JOIN #Tickets t ON t.Id=r.ServiceTicketId ORDER BY r.Id;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Ticket @Body nvarchar(2000),@Kind nvarchar(20)=NULL,@Category nvarchar(40)=NULL,
 @Subject nvarchar(120)=NULL,@Id int=NULL,@Version binary(8)=NULL,@Status nvarchar(20)=NULL,@Share bit=0
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@actor int,@student int,@stay int,@now datetime2(3),@old nvarchar(20),@current binary(8);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SET @now=yys.LocalNow();
  IF @Id IS NULL
  BEGIN
   SELECT @student=StudentId FROM yys.ActiveSession() WHERE [Role]=N'Öğrenci';
   IF @student IS NULL THROW 51015,N'Öğrenci erişimi gerekli.',1;
   EXEC yys.usp_RequireWrite N'Öğrenci',@actor OUTPUT,@TargetStudentId=@student;
   SELECT @stay=Id FROM yys.Stay WHERE StudentId=@student AND EndAt IS NULL;
   IF @stay IS NULL OR @Version IS NOT NULL OR @Status IS NOT NULL THROW 51004,N'Aktif konaklama gerekli.',1;
   DECLARE @block int;
   IF @Share=1
   BEGIN
    SELECT @block=BlockId FROM yys.vBeds WHERE StayId=@stay;
    IF @block IS NULL OR @Category NOT IN(N'Konaklama',N'İnternet',N'Temizlik',N'Diğer')
     THROW 51004,N'Bu başvuru bina müdürüyle paylaşılamaz.',1;
   END;
   INSERT yys.ServiceTicket(SharedBlockId,StayId,AccountId,Kind,Category,Subject,Body,CreatedAt)
   VALUES(@block,@stay,@actor,@Kind,@Category,@Subject,@Body,@now);
   SET @Id=SCOPE_IDENTITY();
   INSERT yys.Notification(AccountId,StaffId,Topic,Message,CreatedAt)
   SELECT Id,StaffId,N'Başvuru',CONCAT(N'Yeni başvuru #',@Id),@now FROM yys.vActiveIdentity WHERE [Role]=N'Yönetici';
  END
  ELSE
  BEGIN
   IF @Share=1 THROW 51004,N'Paylaşım sonradan değiştirilemez.',1;
   EXEC yys.usp_RequireWrite N'Yönetim',@actor OUTPUT;
   SELECT @current=t.[Version],@old=t.[Status],@student=s.StudentId FROM yys.ServiceTicket t WITH(UPDLOCK,HOLDLOCK)
   JOIN yys.Stay s ON s.Id=t.StayId WHERE t.Id=@Id;
   IF @current IS NULL OR @Version IS NULL OR @current<>@Version THROW 51003,N'Başvuru değişti.',1;
   IF @Status IS NULL OR @old=N'Kapandı' OR @Kind IS NOT NULL OR @Category IS NOT NULL OR @Subject IS NOT NULL OR
      NOT (@Status=@old OR (@Status=N'İşlemde' AND @old IN(N'Alındı',N'Çözüldü')) OR
         (@Status=N'Çözüldü' AND @old IN(N'Alındı',N'İşlemde')) OR (@Status=N'Kapandı' AND @old=N'Çözüldü'))
    THROW 51009,N'Geçersiz başvuru durumu.',1;
   INSERT yys.TicketReply(ServiceTicketId,AccountId,[Status],Body,CreatedAt) VALUES(@Id,@actor,@Status,@Body,@now);
   UPDATE yys.ServiceTicket SET [Status]=@Status WHERE Id=@Id;
   INSERT yys.Notification(AccountId,StudentId,Topic,Message,CreatedAt)
   SELECT Id,StudentId,N'Başvuru',CONCAT(N'Başvuru #',@Id,N' · Yeni yanıt'),@now FROM yys.vActiveIdentity WHERE StudentId=@student;
  END;
  INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action]) VALUES(@actor,N'ServiceTicket',@Id,COALESCE(@Status,N'Alındı'));
  COMMIT;
  SELECT @Id AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_BlockTickets @Page int
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @block int=(SELECT BlockId FROM yys.MyBlock(N'Başvuru'));
 IF @block IS NULL THROW 51015,N'Başvuru erişimi yok.',1;
 SELECT t.Id,t.SharedBlockId,t.Kind,t.Category,t.Subject,t.Body,t.CreatedAt,t.[Status],t.[Version],
   CONCAT(s.FirstName,N' ',s.LastName) AS StudentName,COUNT(*) OVER() AS Total
 INTO #Tickets FROM yys.ServiceTicket t JOIN yys.Stay st ON st.Id=t.StayId
 JOIN yys.Student s ON s.Id=st.StudentId
 JOIN yys.vBeds b ON b.StayId=t.StayId AND b.BlockId=t.SharedBlockId
 WHERE t.SharedBlockId=@block
 ORDER BY t.Id DESC OFFSET (CONVERT(bigint,@Page)-1)*10 ROWS FETCH NEXT 10 ROWS ONLY;
 SELECT * FROM #Tickets ORDER BY Id DESC;
 SELECT r.ServiceTicketId,r.Body,r.[Status],r.CreatedAt FROM yys.TicketReply r
 JOIN #Tickets t ON t.Id=r.ServiceTicketId ORDER BY r.Id;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_BlockTicket @Body nvarchar(2000),@Kind nvarchar(20)=NULL,@Category nvarchar(40)=NULL,
 @Subject nvarchar(120)=NULL,@Id int=NULL,@Version binary(8)=NULL,@Status nvarchar(20)=NULL
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@actor int,@student int,@block int,@now datetime2(3),@old nvarchar(20),@current binary(8);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SET @now=yys.LocalNow();
  SELECT @block=BlockId,@actor=ActorId FROM yys.MyBlock(N'Başvuru');
  IF @block IS NULL OR NOT EXISTS(
   SELECT 1 FROM yys.ServiceTicket t JOIN yys.vBeds b ON b.StayId=t.StayId AND b.BlockId=t.SharedBlockId
   WHERE t.Id=@Id AND t.SharedBlockId=@block)
   THROW 51015,N'Bu başvuruya erişiminiz yok.',1;
   SELECT @current=t.[Version],@old=t.[Status],@student=s.StudentId FROM yys.ServiceTicket t WITH(UPDLOCK,HOLDLOCK)
   JOIN yys.Stay s ON s.Id=t.StayId WHERE t.Id=@Id;
   IF @current IS NULL OR @Version IS NULL OR @current<>@Version THROW 51003,N'Başvuru değişti.',1;
   IF @Status IS NULL OR @old=N'Kapandı' OR @Kind IS NOT NULL OR @Category IS NOT NULL OR @Subject IS NOT NULL OR
      NOT (@Status=@old OR (@Status=N'İşlemde' AND @old IN(N'Alındı',N'Çözüldü')) OR
         (@Status=N'Çözüldü' AND @old IN(N'Alındı',N'İşlemde')) OR (@Status=N'Kapandı' AND @old=N'Çözüldü'))
    THROW 51009,N'Geçersiz başvuru durumu.',1;
   INSERT yys.TicketReply(ServiceTicketId,AccountId,[Status],Body,CreatedAt) VALUES(@Id,@actor,@Status,@Body,@now);
   UPDATE yys.ServiceTicket SET [Status]=@Status WHERE Id=@Id;
   INSERT yys.Notification(AccountId,StudentId,Topic,Message,CreatedAt)
   SELECT Id,StudentId,N'Başvuru',CONCAT(N'Başvuru #',@Id,N' · Yeni yanıt'),@now FROM yys.vActiveIdentity WHERE StudentId=@student;
  INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action]) VALUES(@actor,N'ServiceTicket',@Id,COALESCE(@Status,N'Alındı'));
  COMMIT;
  SELECT @Id AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
