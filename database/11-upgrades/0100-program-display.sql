CREATE OR ALTER PROCEDURE yys.usp_Programs @Page int,@Mine bit=0,@Q nvarchar(100)=N'',@Filter nvarchar(20)=N'',@Id int=NULL
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @actor int,@student int,@now datetime2(3)=yys.LocalNow();
 SELECT @actor=Id,@student=StudentId FROM yys.ActiveSession() WHERE [Role] IN(N'Yönetici',N'Öğrenci');
 IF @actor IS NULL THROW 51015,N'Programlara erişim yok.',1;
 SELECT p.Id,p.[Name],p.Organizer,p.[Description],p.Location,p.StartsAt,p.OpensAt,p.ClosesAt,p.Capacity,p.[Status],p.[Version],
 p.Capacity-n.Taken AS Available,w.WindowState,m.AltText,CONVERT(bit,IIF(m.ProgramId IS NULL,0,1)) AS HasPoster,COUNT(*) OVER() AS Total
 INTO #Pages FROM yys.Program p LEFT JOIN yys.ProgramPoster m ON m.ProgramId=p.Id
 CROSS APPLY(SELECT COUNT(*) Taken FROM yys.ProgramApplication a WHERE a.ProgramId=p.Id AND a.[Status]=N'Onaylandı') n
 CROSS APPLY(SELECT CASE WHEN p.[Status]<>N'Yayında' THEN p.[Status] WHEN @now<p.OpensAt THEN N'Yakında'
 WHEN @now>=p.ClosesAt THEN N'Kapalı' WHEN n.Taken>=p.Capacity THEN N'Dolu' ELSE N'Açık' END WindowState) w
 WHERE (@Id IS NULL OR @Id=p.Id) AND (@Filter=N'' OR @Filter=w.WindowState)
 AND (@Q=N'' OR CHARINDEX(@Q,p.[Name] COLLATE Turkish_100_CI_AI)>0 OR CHARINDEX(@Q,p.Organizer COLLATE Turkish_100_CI_AI)>0)
 AND (@student IS NULL OR (@Mine=0 AND p.[Status]=N'Yayında' AND EXISTS(SELECT 1 FROM yys.ProgramEligible(p.Id,@student)))
 OR (@Mine=1 AND EXISTS(SELECT 1 FROM yys.ProgramApplication a WHERE a.ProgramId=p.Id AND a.StudentId=@student)))
 ORDER BY p.Id DESC OFFSET (CONVERT(bigint,@Page)-1)*12 ROWS FETCH NEXT 12 ROWS ONLY;
 SELECT * FROM #Pages ORDER BY Id DESC;
 SELECT a.ProgramId,a.Id,a.[Status],a.[Version],a.AppliedAt,a.ChangedAt,a.Reason,CONCAT(s.FirstName,N' ',s.LastName) StudentName
 FROM yys.ProgramApplication a JOIN #Pages p ON p.Id=a.ProgramId JOIN yys.Student s ON s.Id=a.StudentId
 WHERE @student IS NULL OR a.StudentId=@student ORDER BY a.Id;
 SELECT a.ProgramId,a.BlockId,b.[Name] AS BlockName FROM yys.ProgramAudience a
 JOIN #Pages p ON p.Id=a.ProgramId JOIN yys.Block b ON b.Id=a.BlockId
 ORDER BY a.ProgramId,b.Code;
END;
GO
