CREATE OR ALTER PROCEDURE yys.usp_Programs @Page int,@Mine bit=0,@Q nvarchar(100)=N'',@Filter nvarchar(20)=N'',@Id int=NULL,@Applicant nvarchar(100)=N'',@Decision nvarchar(20)=N'',@Part int=1,@Focus int=NULL
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @actor int,@student int,@now datetime2(3)=yys.LocalNow();
 SELECT @actor=Id,@student=StudentId FROM yys.ActiveSession() WHERE [Role] IN(N'Yönetici',N'Öğrenci');
 IF @actor IS NULL THROW 51015,N'Programlara erişim yok.',1;
 SELECT p.Id,p.[Name],p.Organizer,p.[Description],p.Location,p.StartsAt,p.OpensAt,p.ClosesAt,p.Capacity,p.[Status],p.[Version],
 CASE WHEN @student IS NULL THEN n.Applications END Applications,
 CASE WHEN @student IS NULL THEN n.Pending END Pending,
 CASE WHEN @student IS NULL THEN n.Rejected END Rejected,
 CASE WHEN @student IS NULL THEN n.Taken END Approved,
 p.Capacity-n.Taken AS Available,w.WindowState,m.AltText,CONVERT(bit,IIF(m.ProgramId IS NULL,0,1)) AS HasPoster,COUNT(*) OVER() AS Total
 INTO #Pages FROM yys.Program p LEFT JOIN yys.ProgramPoster m ON m.ProgramId=p.Id
 CROSS APPLY(SELECT COUNT(*) Applications,COUNT(CASE WHEN a.Status=N'Bekliyor' THEN 1 END) Pending,
 COUNT(CASE WHEN a.Status=N'Reddedildi' THEN 1 END) Rejected,COUNT(CASE WHEN a.Status=N'Onaylandı' THEN 1 END) Taken
 FROM yys.ProgramApplication a WHERE a.ProgramId=p.Id) n
 CROSS APPLY(SELECT CASE WHEN p.[Status]<>N'Yayında' THEN p.[Status] WHEN @now<p.OpensAt THEN N'Yakında'
 WHEN @now>=p.ClosesAt THEN N'Kapalı' WHEN n.Taken>=p.Capacity THEN N'Dolu' ELSE N'Açık' END WindowState) w
 WHERE (@Id IS NULL OR @Id=p.Id) AND (@Filter=N'' OR @Filter=w.WindowState)
 AND (@Q=N'' OR CHARINDEX(@Q,p.[Name] COLLATE Turkish_100_CI_AI)>0 OR CHARINDEX(@Q,p.Organizer COLLATE Turkish_100_CI_AI)>0)
 AND (@student IS NULL OR (@Mine=0 AND p.[Status]=N'Yayında' AND EXISTS(SELECT 1 FROM yys.ProgramEligible(p.Id,@student)))
 OR (@Mine=1 AND EXISTS(SELECT 1 FROM yys.ProgramApplication a WHERE a.ProgramId=p.Id AND a.StudentId=@student)))
 ORDER BY p.Id DESC OFFSET (CONVERT(bigint,@Page)-1)*12 ROWS FETCH NEXT 12 ROWS ONLY;
 SELECT * FROM #Pages ORDER BY Id DESC;
 SELECT COUNT(*) OVER() AS Matches,CASE WHEN @student IS NULL THEN s.Id END StudentId,
 CASE WHEN @student IS NULL THEN s.Number END StudentNumber,a.ProgramId,a.Id,a.[Status],a.[Version],a.AppliedAt,a.ChangedAt,a.Reason,CONCAT(s.FirstName,N' ',s.LastName) StudentName
 FROM yys.ProgramApplication a JOIN #Pages p ON p.Id=a.ProgramId JOIN yys.Student s ON s.Id=a.StudentId
 WHERE a.StudentId=@student OR (@student IS NULL AND @Id IS NOT NULL
   AND (@Decision=N'' OR a.Status=@Decision) AND (@Applicant=N'' OR CHARINDEX(@Applicant,CONCAT(s.Number,N' ',s.FirstName,N' ',s.LastName))>0))
 ORDER BY CASE WHEN a.Id=@Focus THEN 0 ELSE 1 END,a.Id DESC
 OFFSET (CONVERT(bigint,@Part)-1)*20 ROWS FETCH NEXT 20 ROWS ONLY;
 SELECT a.ProgramId,a.BlockId,b.[Name] AS BlockName FROM yys.ProgramAudience a
 JOIN #Pages p ON p.Id=a.ProgramId JOIN yys.Block b ON b.Id=a.BlockId
 ORDER BY a.ProgramId,b.Code;
END;
GO
