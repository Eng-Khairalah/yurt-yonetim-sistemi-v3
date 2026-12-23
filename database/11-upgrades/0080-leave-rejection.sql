-- Eski retlere gerekçe uydurulmaz. Yeni retler her iki yazma yolunda doğrulanır.
ALTER TABLE yys.LeaveRequest ADD RejectionReason nvarchar(240) NULL;
GO
ALTER TABLE yys.LeaveRequest WITH CHECK ADD CONSTRAINT CK_LeaveRequest_Rejection
 CHECK(RejectionReason IS NULL OR ([Status]=N'Reddedildi' AND LEN(LTRIM(RejectionReason))>0));
GO
CREATE OR ALTER PROCEDURE yys.usp_Decide
 @Id int, @Status nvarchar(16), @Version binary(8), @RejectionReason nvarchar(240)=NULL
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@Result int,@now datetime2(3);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SET @now=yys.LocalNow();
  IF NOT EXISTS(SELECT 1 FROM yys.LeaveRequest WHERE Id=@Id) THROW 51001,N'İzin yok.',1;
  IF @Status=N'Reddedildi' AND NULLIF(TRIM(@RejectionReason),N'') IS NULL THROW 51029,N'Ret gerekçesi gerekli.',1;
  UPDATE yys.LeaveRequest SET [Status]=@Status,RejectionReason=TRIM(@RejectionReason) WHERE Id=@Id AND [Version]=@Version AND [Status]<>@Status;
  IF @@ROWCOUNT<>1 THROW 51003,N'İzin güncel değil.',1;
  SET @Result=@Id;
  COMMIT;
  SELECT @Result AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_PortalLeaves @Page int
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @student int,@block int,@actor int,@role nvarchar(16);
 SELECT @actor=Id,@student=StudentId,@block=BlockId,@role=[Role] FROM yys.ActiveSession()
 WHERE [Role]=N'Öğrenci' OR ([Role]=N'Bina Müdürü' AND CanDecideLeave=1);
 IF @actor IS NULL THROW 51015,N'İzin listesine erişilemiyor.',1;
 SELECT l.Id,l.StartAt,l.EndAt,l.Reason,l.RejectionReason,l.[Status],l.[Version],COUNT(*) OVER() AS Total,
   CONCAT(s.FirstName,N' ',s.LastName) AS StudentName,
   CONVERT(bit,IIF(EXISTS(SELECT 1 FROM yys.LeaveStatusHistory h WHERE h.LeaveRequestId=l.Id
       AND h.[Status]=N'Taslak' AND h.AccountId=@actor),1,0)) AS OwnDraft
 INTO #Selected FROM yys.LeaveRequest l JOIN yys.Stay t ON t.Id=l.StayId
 JOIN yys.Student s ON s.Id=t.StudentId
 WHERE (@role=N'Öğrenci' AND t.StudentId=@student)
    OR (@role=N'Bina Müdürü' AND l.[Status]=N'Bekliyor' AND EXISTS(
       SELECT 1 FROM yys.vBeds b WHERE b.StayId=t.Id AND b.BlockId=@block))
 ORDER BY l.Id DESC OFFSET (CONVERT(bigint,@Page)-1)*20 ROWS FETCH NEXT 20 ROWS ONLY;
 SELECT * FROM #Selected ORDER BY Id DESC;
 SELECT h.LeaveRequestId,h.[Status],h.ChangedAt FROM yys.LeaveStatusHistory h
 JOIN #Selected l ON l.Id=h.LeaveRequestId ORDER BY h.Id;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_PortalLeave
 @Action nvarchar(16),@Id int=NULL,@Version binary(8)=NULL,
 @StartAt datetime2(3)=NULL,@EndAt datetime2(3)=NULL,@Reason nvarchar(240)=NULL,@RejectionReason nvarchar(240)=NULL
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@actor int,@student int,@block int,@stay int,@status nvarchar(16),@current binary(8);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  IF @Id IS NULL
  BEGIN
    SELECT @student=StudentId FROM yys.ActiveSession() WHERE [Role]=N'Öğrenci';
    EXEC yys.usp_RequireWrite N'Öğrenci',@actor OUTPUT,@TargetStudentId=@student;
    SELECT @stay=Id FROM yys.Stay WHERE StudentId=@student AND EndAt IS NULL;
    IF @stay IS NULL OR @Version IS NOT NULL OR @Action IS NULL OR @Action NOT IN(N'Taslak',N'Gönder')
       OR @StartAt IS NULL OR @EndAt IS NULL OR @StartAt<yys.LocalNow() OR @StartAt>=@EndAt
       OR NULLIF(LTRIM(RTRIM(@Reason)),N'') IS NULL THROW 51004,N'Tarih ve konaklamayı kontrol edin.',1;
    INSERT yys.LeaveRequest(StayId,StartAt,EndAt,Reason) VALUES(@stay,@StartAt,@EndAt,@Reason);
    SET @Id=SCOPE_IDENTITY();
    IF @Action=N'Gönder' UPDATE yys.LeaveRequest SET [Status]=N'Bekliyor' WHERE Id=@Id;
  END
  ELSE
  BEGIN
    SELECT @student=t.StudentId,@block=b.BlockId,@status=l.[Status],@current=l.[Version]
    FROM yys.LeaveRequest l WITH(UPDLOCK,HOLDLOCK) JOIN yys.Stay t ON t.Id=l.StayId
    JOIN yys.vBeds b ON b.StayId=t.Id WHERE l.Id=@Id AND t.EndAt IS NULL;
    IF @current IS NULL THROW 51015,N'İzin erişilebilir değil.',1;
    IF @Action IN(N'Onaylandı',N'Reddedildi')
    BEGIN
      EXEC yys.usp_RequireWrite N'İzin kararı',@actor OUTPUT,@TargetBlockId=@block;
      IF @Action=N'Reddedildi' AND NULLIF(TRIM(@RejectionReason),N'') IS NULL THROW 51029,N'Ret gerekçesi gerekli.',1;
      IF @status<>N'Bekliyor' THROW 51009,N'Bekleyen talep gerekli.',1;
    END
    ELSE
    BEGIN
      EXEC yys.usp_RequireWrite N'Öğrenci',@actor OUTPUT,@TargetStudentId=@student;
      IF @Action IS NULL OR NOT ((@Action=N'Geri çek' AND @status=N'Bekliyor')
        OR (@Action IN(N'Sil',N'Gönder') AND @status=N'Taslak' AND EXISTS(
          SELECT 1 FROM yys.LeaveStatusHistory WHERE LeaveRequestId=@Id AND AccountId=@actor AND [Status]=N'Taslak')))
        THROW 51009,N'İzin durumu uygun değil.',1;
    END;
    IF @Version IS NULL OR @Version<>@current THROW 51003,N'Talep değişti.',1;
    IF @Action=N'Sil' DELETE yys.LeaveRequest WHERE Id=@Id;
    ELSE UPDATE yys.LeaveRequest SET [Status]=CASE @Action WHEN N'Gönder' THEN N'Bekliyor'
        WHEN N'Geri çek' THEN N'İptal' ELSE @Action END,RejectionReason=TRIM(@RejectionReason) WHERE Id=@Id;
  END;
  COMMIT;
  SELECT @Id AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
-- Yalnız yurt müdürünün inceleme ekranı. Kaynak tabloların güncel durumunu okur.
CREATE OR ALTER PROCEDURE yys.usp_ReviewQueue
    @Kind nvarchar(20)=NULL, @History bit=0, @Page int=1
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS(SELECT 1 FROM yys.ActiveSession() WHERE [Role]=N'Yönetici')
        THROW 51015,N'İnceleme yetkisi gerekli.',1;
    IF @Page IS NULL OR @Page<1 OR @History IS NULL OR @Kind NOT IN
       (N'İzin',N'Taşıma',N'Ayrılış',N'Başvuru',N'İnternet',N'Program')
        THROW 51004,N'İnceleme filtresini kontrol edin.',1;

    ;WITH Requests(Kind,Id,StudentId,EventAt,[Status],Detail,Decision,ProgramId,Closed) AS (
        SELECT N'İzin',l.Id,s.StudentId,COALESCE(h.ChangedAt,l.StartAt),l.[Status],
               CONCAT(CONVERT(char(10),l.StartAt,104),N' – ',CONVERT(char(10),l.EndAt,104),N' · ',l.Reason),
               CAST(l.RejectionReason AS nvarchar(2000)),CAST(NULL AS int),IIF(l.[Status]=N'Bekliyor',0,1)
        FROM yys.LeaveRequest l JOIN yys.Stay s ON s.Id=l.StayId
        OUTER APPLY (SELECT TOP(1) ChangedAt FROM yys.LeaveStatusHistory
                     WHERE LeaveRequestId=l.Id ORDER BY Id DESC) h
        WHERE l.[Status]<>N'Taslak'
        UNION ALL
        SELECT N'Taşıma',m.Id,s.StudentId,COALESCE(m.ClosedAt,m.RequestedAt),m.[Status],
               CONCAT(b.Label,N' · ',m.Reason),m.DecisionReason,NULL,IIF(m.ClosedAt IS NULL,0,1)
        FROM yys.MoveRequest m JOIN yys.Placement p ON p.Id=m.PlacementId
        JOIN yys.Stay s ON s.Id=p.StayId JOIN yys.vBeds b ON b.BedId=m.BedId
        UNION ALL
        SELECT N'Ayrılış',d.Id,s.StudentId,COALESCE(d.ClosedAt,d.RequestedAt),
               COALESCE(d.Outcome,N'Bekliyor'),d.Reason,NULL,NULL,IIF(d.ClosedAt IS NULL,0,1)
        FROM yys.DepartureRequest d JOIN yys.Placement p ON p.Id=d.PlacementId
        JOIN yys.Stay s ON s.Id=p.StayId WHERE d.Escalated=1
        UNION ALL
        SELECT N'Başvuru',t.Id,s.StudentId,COALESCE(r.CreatedAt,t.CreatedAt),t.[Status],
               CONCAT(t.Kind,N' · ',t.Subject),r.Body,NULL,IIF(t.[Status] IN(N'Alındı',N'İşlemde'),0,1)
        FROM yys.ServiceTicket t JOIN yys.Stay s ON s.Id=t.StayId
        OUTER APPLY (SELECT TOP(1) Body,CreatedAt FROM yys.TicketReply WHERE ServiceTicketId=t.Id ORDER BY Id DESC) r
        UNION ALL
        SELECT N'İnternet',a.Id,s.StudentId,COALESCE(e.EventAt,a.AcceptedAt),a.[Status],
               CONCAT(N'Kullanım koşulları · ',a.TermsVersion),e.Reason,NULL,IIF(a.[Status]=N'Bekliyor',0,1)
        FROM yys.InternetAccess a JOIN yys.Stay s ON s.Id=a.StayId
        OUTER APPLY (SELECT TOP(1) EventAt,Reason FROM yys.InternetEvent WHERE InternetAccessId=a.Id ORDER BY Id DESC) e
        UNION ALL
        SELECT N'Program',a.Id,a.StudentId,COALESCE(a.ChangedAt,a.AppliedAt),a.[Status],
               p.Name,a.Reason,p.Id,IIF(a.[Status]=N'Bekliyor',0,1)
        FROM yys.ProgramApplication a JOIN yys.Program p ON p.Id=a.ProgramId
    )
    SELECT r.Kind,r.Id,r.StudentId,r.EventAt,r.[Status],r.Detail,r.Decision,r.ProgramId,
           CONCAT(s.FirstName,N' ',s.LastName) AS StudentName,s.[Number],COUNT(*) OVER() AS Total
    FROM Requests r JOIN yys.Student s ON s.Id=r.StudentId
    WHERE r.Closed=@History AND (@Kind IS NULL OR r.Kind=@Kind)
    ORDER BY r.EventAt DESC,r.Kind,r.Id DESC
    OFFSET (CONVERT(bigint,@Page)-1)*12 ROWS FETCH NEXT 12 ROWS ONLY;
END;
GO
