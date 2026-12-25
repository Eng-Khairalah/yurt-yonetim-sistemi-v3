CREATE OR ALTER PROCEDURE yys.usp_InternetDesk
 @Page int,@Q nvarchar(100)=N'',@BlockId int=NULL,@Status nvarchar(20)=NULL,@From date=NULL,@Until date=NULL
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @actor int,@role nvarchar(16),@scope int,@issues bit=0;
 SELECT @actor=Id,@role=[Role] FROM yys.ActiveSession();
 IF @role=N'Bina Müdürü'
 BEGIN
  SELECT @scope=BlockId FROM yys.MyBlock(N'İnternet');
  IF @scope IS NULL OR @BlockId<>@scope THROW 51015,N'Bina yetkisi gerekli.',1;
  SET @BlockId=@scope;
  IF EXISTS(SELECT 1 FROM yys.MyBlock(N'Başvuru') WHERE BlockId=@scope) SET @issues=1;
 END
 ELSE IF @role=N'Yönetici' SET @issues=1;
 ELSE THROW 51015,N'İnternet yönetimi yetkisi gerekli.',1;
 IF @Page IS NULL OR @Page<1 OR @From>@Until OR @Status NOT IN(N'Bekliyor',N'Etkin',N'Askıda',N'İptal',N'Reddedildi',N'Sona erdi')
  THROW 51004,N'Geçersiz filtre.',1;

 SELECT i.Id,i.[Version],i.AcceptedAt,i.TermsVersion,i.[Status],i.EndedAt,
 s.Number AS StudentNumber,CONCAT(s.FirstName,N' ',s.LastName) AS StudentName,
 b.Label,b.BlockId,b.BlockCode,p.StartAt
 INTO #Filtered FROM yys.InternetAccess i
 JOIN yys.Stay t ON t.Id=i.StayId JOIN yys.Student s ON s.Id=t.StudentId
 LEFT JOIN yys.vBeds b ON b.StayId=t.Id
 LEFT JOIN yys.Placement p ON p.Id=b.PlacementId
 WHERE (@scope IS NULL OR (b.BlockId=@scope AND i.EndedAt IS NULL))
 AND (@BlockId IS NULL OR b.BlockId=@BlockId)
 AND (@Status IS NULL OR i.Status=@Status)
 AND (@From IS NULL OR i.AcceptedAt>=@From)
 AND (@Until IS NULL OR CONVERT(date,i.AcceptedAt)<=@Until)
 AND (@Q=N'' OR CHARINDEX(@Q,s.Number)>0 OR CHARINDEX(@Q,CONCAT(s.FirstName,N' ',s.LastName))>0
      OR i.Id=TRY_CONVERT(int,REPLACE(@Q,N'#',N''))) OPTION(RECOMPILE);

 SELECT CONVERT(bit,0) Eligible,COUNT(*) Total,
 COUNT(CASE WHEN Status=N'Etkin' THEN 1 END) ActiveCount,
 COUNT(CASE WHEN Status=N'Bekliyor' THEN 1 END) PendingCount,
 COUNT(CASE WHEN Status=N'Askıda' THEN 1 END) SuspendedCount,
 @issues CanSeeIssues FROM #Filtered;
 SELECT *,COUNT(*) OVER() Total INTO #Page FROM #Filtered
 ORDER BY IIF(EndedAt IS NULL,0,1),Id DESC OFFSET (CONVERT(bigint,@Page)-1)*15 ROWS FETCH NEXT 15 ROWS ONLY;
 SELECT * FROM #Page ORDER BY IIF(EndedAt IS NULL,0,1),Id DESC;
 SELECT e.InternetAccessId,e.Status,e.EventAt,e.Reason,
 CASE WHEN e.AccountId IS NULL THEN N'Sistem' WHEN @scope IS NULL THEN CONCAT(N'Hesap #',e.AccountId)
      WHEN e.AccountId=@actor THEN N'Siz' ELSE N'Diğer hesap' END AS Actor
 FROM yys.InternetEvent e JOIN #Page i ON e.InternetAccessId=i.Id
 WHERE @scope IS NULL OR e.EventAt>=i.StartAt ORDER BY e.EventAt,e.Id;
 SELECT Id,Code,Name FROM yys.Block WHERE @scope IS NULL OR Id=@scope ORDER BY Code;
 SELECT BlockCode,Status,COUNT(*) Total FROM #Filtered GROUP BY BlockCode,Status ORDER BY BlockCode,Status;

 SELECT t.Id,t.Subject,t.Body,t.CreatedAt,t.Status,s.Number StudentNumber,
 CONCAT(s.FirstName,N' ',s.LastName) StudentName,b.Label
 INTO #Issues FROM yys.ServiceTicket t JOIN yys.Stay st ON st.Id=t.StayId
 JOIN yys.Student s ON s.Id=st.StudentId LEFT JOIN yys.vBeds b ON b.StayId=t.StayId
 WHERE @issues=1 AND t.Category=N'İnternet'
 AND (@scope IS NULL OR (t.SharedBlockId=@scope AND b.BlockId=@scope))
 AND (@BlockId IS NULL OR b.BlockId=@BlockId)
 AND (@From IS NULL OR t.CreatedAt>=@From)
 AND (@Until IS NULL OR CONVERT(date,t.CreatedAt)<=@Until)
 AND (@Q=N'' OR CHARINDEX(@Q,s.Number)>0 OR CHARINDEX(@Q,CONCAT(s.FirstName,N' ',s.LastName))>0
      OR t.Id=TRY_CONVERT(int,REPLACE(@Q,N'#',N'')));
 SELECT COUNT(*) Total,COUNT(CASE WHEN Status IN(N'Alındı',N'İşlemde') THEN 1 END) OpenCount FROM #Issues;
 SELECT * INTO #IssuePage FROM #Issues ORDER BY Id DESC OFFSET (CONVERT(bigint,@Page)-1)*15 ROWS FETCH NEXT 15 ROWS ONLY;
 SELECT * FROM #IssuePage ORDER BY Id DESC;
 SELECT r.ServiceTicketId,r.Body,r.Status,r.CreatedAt,
 CASE WHEN r.AccountId IS NULL THEN N'Sistem' WHEN @scope IS NULL THEN CONCAT(N'Hesap #',r.AccountId)
      WHEN r.AccountId=@actor THEN N'Siz' ELSE N'Diğer hesap' END AS Actor
 FROM yys.TicketReply r
 JOIN #IssuePage t ON t.Id=r.ServiceTicketId ORDER BY r.CreatedAt,r.Id;
END;
GO
