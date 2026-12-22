ALTER TABLE yys.Bed ADD RetiredAt datetime2(3) NULL,RetiredBy int NULL,RetirementReason nvarchar(240) NULL;
GO
ALTER TABLE yys.Bed WITH CHECK ADD
 CONSTRAINT FK_Bed_RetiredBy FOREIGN KEY(RetiredBy) REFERENCES yys.Account(Id),
 CONSTRAINT CK_Bed_Retirement CHECK (
 (RetiredAt IS NULL AND RetiredBy IS NULL AND RetirementReason IS NULL)
 OR (Enabled=0 AND RetiredAt IS NOT NULL AND RetiredBy IS NOT NULL AND RetirementReason IS NOT NULL
 AND LEN(LTRIM(RTRIM(RetirementReason)))>0));
GO
CREATE OR ALTER TRIGGER yys.tr_RetiredBed ON yys.Bed AFTER UPDATE AS
BEGIN
 SET NOCOUNT ON;
 IF EXISTS(SELECT 1 FROM deleted WHERE RetiredAt IS NOT NULL)
    THROW 51009,N'Kaldırılmış yatak değiştirilemez.',1;
END;
GO
CREATE OR ALTER VIEW yys.vBeds AS
SELECT b.Id BedId,r.Id RoomId,k.Id BlockId,k.Code BlockCode,r.[Number] RoomNumber,b.Code BedCode,
 yys.LocationLabel(k.Code,r.[Number],b.Code) Label,
 CONVERT(bit,CASE WHEN b.Enabled=1 AND r.Enabled=1 THEN 1 ELSE 0 END) Enabled,
 CASE WHEN b.RetiredAt IS NOT NULL THEN N'Kaldırıldı' WHEN b.Enabled=0 OR r.Enabled=0 THEN N'Bakımda' WHEN p.Id IS NULL THEN N'Boş' ELSE N'Dolu' END [State],
 p.Id PlacementId,p.StayId,s.StudentId
FROM yys.Bed b JOIN yys.Room r ON r.Id=b.RoomId JOIN yys.Block k ON k.Id=r.BlockId
LEFT JOIN yys.Placement p ON p.BedId=b.Id AND p.EndAt IS NULL
LEFT JOIN yys.Stay s ON s.Id=p.StayId;
GO
CREATE OR ALTER PROCEDURE yys.usp_LocalRooms @Page int
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @block int=(SELECT BlockId FROM yys.ActiveSession() WHERE [Role]=N'Bina Müdürü');
 IF @block IS NULL THROW 51015,N'Bina yetkisi gerekli.',1;
 SELECT Id,[Number],Enabled,COUNT(*) OVER() AS Total INTO #Rooms FROM yys.Room
 WHERE BlockId=@block ORDER BY [Number],Id OFFSET (CONVERT(bigint,@Page)-1)*10 ROWS FETCH NEXT 10 ROWS ONLY;
 SELECT * FROM #Rooms ORDER BY [Number],Id;
 SELECT v.RoomId,v.Label,v.BedId,v.[State],b.[Version] FROM yys.vBeds v JOIN #Rooms r ON r.Id=v.RoomId
 JOIN yys.Bed b ON b.Id=v.BedId WHERE v.BlockId=@block ORDER BY v.BedCode,v.BedId;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_LocalBed
 @RoomId int,@BedId int=NULL,@Code nvarchar(12)=NULL,@Version binary(8)=NULL,@Reason nvarchar(240)=NULL
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@actor int,@block int,@current binary(8);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SELECT @block=BlockId FROM yys.Room WITH(UPDLOCK,HOLDLOCK) WHERE Id=@RoomId AND Enabled=1;
  IF @block IS NULL THROW 51015,N'Etkin bir oda seçin.',1;
  EXEC yys.usp_RequireWrite N'Yatak',@actor OUTPUT,@TargetBlockId=@block;
  IF @BedId IS NULL
  BEGIN
   IF NULLIF(LTRIM(RTRIM(@Code)),N'') IS NULL OR @Version IS NOT NULL OR @Reason IS NOT NULL
     THROW 51004,N'Yatak kodu gerekli.',1;
   INSERT yys.Bed(RoomId,Code,Enabled) VALUES(@RoomId,@Code,1);
   SET @BedId=SCOPE_IDENTITY();
  END
  ELSE
  BEGIN
   IF NULLIF(LTRIM(RTRIM(@Reason)),N'') IS NULL OR @Code IS NOT NULL THROW 51004,N'Gerekçe gerekli.',1;
   SELECT @current=[Version] FROM yys.Bed WITH(UPDLOCK,HOLDLOCK)
    WHERE Id=@BedId AND RoomId=@RoomId AND Enabled=1 AND RetiredAt IS NULL;
   IF @current IS NULL OR @Version IS NULL OR @Version<>@current THROW 51003,N'Yatak değişti.',1;
   IF EXISTS(SELECT 1 FROM yys.Placement WHERE BedId=@BedId AND EndAt IS NULL)
    THROW 51002,N'Dolu yatak kaldırılamaz.',1;
   UPDATE yys.Bed SET Enabled=0,RetiredAt=yys.LocalNow(),RetiredBy=@actor,RetirementReason=@Reason WHERE Id=@BedId;
  END;
  COMMIT;
  SELECT @BedId AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
