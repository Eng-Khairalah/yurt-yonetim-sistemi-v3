CREATE OR ALTER PROCEDURE yys.usp_PortalLeaves @Page int
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @student int,@block int,@actor int,@role nvarchar(16);
 SELECT @actor=Id,@student=StudentId,@block=BlockId,@role=[Role] FROM yys.ActiveSession()
 WHERE [Role]=N'Öğrenci' OR ([Role]=N'Bina Müdürü' AND CanDecideLeave=1);
 IF @actor IS NULL THROW 51015,N'İzin listesine erişilemiyor.',1;
 SELECT l.Id,l.StartAt,l.EndAt,l.Reason,l.[Status],l.[Version],COUNT(*) OVER() AS Total,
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
 @StartAt datetime2(3)=NULL,@EndAt datetime2(3)=NULL,@Reason nvarchar(240)=NULL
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
        WHEN N'Geri çek' THEN N'İptal' ELSE @Action END WHERE Id=@Id;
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
