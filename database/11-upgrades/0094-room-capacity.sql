CREATE OR ALTER PROCEDURE yys.usp_RequireWrite
    @Policy nvarchar(20), @Actor int OUTPUT,
    @TargetBlockId int=NULL, @TargetStudentId int=NULL, @DestinationBlockId int=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>1 OR XACT_STATE()<>1 OR
       ISNULL(APPLOCK_MODE(N'public',N'yys:write',N'Transaction'),N'NoLock')<>N'Exclusive'
        THROW 51011,N'Yazma işlemi ve kilit gerekli.',1;
    DECLARE @role nvarchar(16),@student int,@block int,@leave bit,@move bit;
    SET @Actor=NULL;
    SELECT @Actor=Id,@role=[Role],@student=StudentId,@block=BlockId,
           @leave=CanDecideLeave,@move=CanDecideMove
    FROM yys.ActiveSession();
    IF @Actor IS NULL THROW 51015,N'Oturum değişti. Yeniden giriş yapın.',1;
    IF @role=N'Yönetici' AND @Policy IN(N'Yönetim',N'Yatak',N'Kapasite',N'Kayıt',N'Ayrılış',N'İzin kararı',N'Taşıma kararı') RETURN;
    IF @role=N'Öğrenci' AND @Policy=N'Öğrenci' AND @student=@TargetStudentId RETURN;
    IF @role=N'Bina Müdürü' AND @block=@TargetBlockId AND (
        @Policy IN(N'Kapasite',N'Kayıt',N'Ayrılış')
        OR (@Policy=N'İzin kararı' AND @leave=1)
        OR (@Policy=N'Taşıma kararı' AND @move=1 AND @block=@DestinationBlockId)
    ) RETURN;
    THROW 51015,N'Bu işlem için yetkiniz yok.',1;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_LocalRooms @Page int
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @block int=(SELECT BlockId FROM yys.ActiveSession() WHERE [Role]=N'Bina Müdürü');
 IF @block IS NULL THROW 51015,N'Bina yetkisi gerekli.',1;
 SELECT Id,[Number],Enabled,[Version],COUNT(*) OVER() AS Total INTO #Rooms FROM yys.Room
 WHERE BlockId=@block ORDER BY [Number],Id OFFSET (CONVERT(bigint,@Page)-1)*10 ROWS FETCH NEXT 10 ROWS ONLY;
 SELECT * FROM #Rooms ORDER BY [Number],Id;
 SELECT v.RoomId,v.Label,v.BedId,v.[State],b.[Version] FROM yys.vBeds v JOIN #Rooms r ON r.Id=v.RoomId
 JOIN yys.Bed b ON b.Id=v.BedId WHERE v.BlockId=@block ORDER BY v.BedCode,v.BedId;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_RoomCapacity
 @RoomId int, @RoomVersion binary(8), @Expected int, @Target int,
 @Selection nvarchar(max), @Reason nvarchar(240)=NULL, @Maintenance bit=NULL
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@actor int,@block int,@version binary(8),@current int;
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SELECT @block=BlockId,@version=[Version] FROM yys.Room WITH(UPDLOCK,HOLDLOCK) WHERE Id=@RoomId AND Enabled=1;
  IF @block IS NULL THROW 51015,N'Etkin oda gerekli.',1;
  EXEC yys.usp_RequireWrite N'Kapasite',@actor OUTPUT,@TargetBlockId=@block;
  SELECT @current=COUNT(*) FROM yys.Bed WITH(UPDLOCK,HOLDLOCK) WHERE RoomId=@RoomId AND RetiredAt IS NULL;
  IF @RoomVersion IS NULL OR @RoomVersion<>@version OR @Expected IS NULL OR @current<>@Expected
   THROW 51003,N'Oda veya kapasite değişti.',1;
  IF @Target IS NULL OR @Target<0 OR ABS(@Target-@current)>500 OR ISNULL(ISJSON(@Selection),0)<>1
   THROW 51004,N'Kapasite geçersiz.',1;
  DECLARE @beds TABLE(Id int PRIMARY KEY,Rev binary(8) NOT NULL);
  INSERT @beds SELECT id,CONVERT(binary(8),rev,2) FROM OPENJSON(@Selection) WITH(id int,rev varchar(16));
  DECLARE @n int=@@ROWCOUNT;
  IF (@Maintenance IS NOT NULL AND (@n<>1 OR @Target<>@current))
   OR (@Maintenance IS NULL AND (@Target=@current OR @n<>IIF(@Target<@current,@current-@Target,0)))
   THROW 51004,N'Yatak seçimini kontrol edin.',1;
  IF EXISTS(SELECT 1 FROM @beds t LEFT JOIN yys.Bed b ON b.Id=t.Id AND b.RoomId=@RoomId
      AND b.[Version]=t.Rev AND b.RetiredAt IS NULL WHERE b.Id IS NULL)
   THROW 51003,N'Yatak değişti.',1;
  IF EXISTS(SELECT 1 FROM @beds t JOIN yys.Placement p WITH(UPDLOCK,HOLDLOCK) ON p.BedId=t.Id AND p.EndAt IS NULL)
   THROW 51005,N'Dolu yatak değiştirilemez.',1;
  IF @Maintenance IS NOT NULL
  BEGIN
   UPDATE b SET Enabled=1-@Maintenance FROM yys.Bed b JOIN @beds t ON b.Id=t.Id WHERE b.Enabled=@Maintenance;
   IF @@ROWCOUNT<>1 THROW 51009,N'Yatak durumu değişmedi.',1;
  END
  ELSE IF @Target<@current
  BEGIN
   IF NULLIF(TRIM(@Reason),N'') IS NULL THROW 51004,N'Gerekçe gerekli.',1;
   UPDATE b SET Enabled=0,RetiredAt=yys.LocalNow(),RetiredBy=@actor,RetirementReason=@Reason
   FROM yys.Bed b JOIN @beds t ON t.Id=b.Id;
  END
  ELSE
  BEGIN
   DECLARE @next bigint=(SELECT COUNT_BIG(*) FROM yys.Bed WHERE RoomId=@RoomId),@code nvarchar(12);
   WHILE @current<@Target
   BEGIN
    SET @next+=1;
    SET @code=CONVERT(nvarchar(12),@next);
    IF NOT EXISTS(SELECT 1 FROM yys.Bed WHERE RoomId=@RoomId AND Code=@code)
    BEGIN
     INSERT yys.Bed(RoomId,Code,Enabled) VALUES(@RoomId,@code,1);
     SET @current+=1;
    END;
   END;
  END;
  UPDATE yys.Room SET Enabled=1 WHERE Id=@RoomId;
  COMMIT;
  SELECT @RoomId Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
