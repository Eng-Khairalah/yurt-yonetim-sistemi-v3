-- Geçmiş kararları değiştirmeden İstanbul saatiyle işaretle.
CREATE OR ALTER PROCEDURE yys.usp_PortalLeaves @Page int
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @student int,@block int,@actor int,@role nvarchar(16);
 SELECT @actor=Id,@student=StudentId,@block=BlockId,@role=[Role] FROM yys.ActiveSession()
 WHERE [Role]=N'Öğrenci' OR ([Role]=N'Bina Müdürü' AND CanDecideLeave=1);
 IF @actor IS NULL THROW 51015,N'İzin listesine erişilemiyor.',1;
 SELECT l.Id,l.StartAt,l.EndAt,l.Reason,l.RejectionReason,
   CONVERT(bit,IIF(l.EndAt<=yys.LocalNow() AND l.Status IN(N'Taslak',N'Bekliyor'),1,0)) AS Expired,l.[Status],l.[Version],COUNT(*) OVER() AS Total,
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
               CONCAT(IIF(l.EndAt<=yys.LocalNow() AND l.Status=N'Bekliyor',N'Süresi doldu · ',N''),CONVERT(char(10),l.StartAt,104),N' – ',CONVERT(char(10),l.EndAt,104),N' · ',l.Reason),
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
