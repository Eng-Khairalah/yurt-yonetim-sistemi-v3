-- Yetki konaklamaya bağlıdır. Oda değiştiğinde yeni etkin yerleştirme üzerinden doğrulanır.
CREATE OR ALTER PROCEDURE yys.usp_BlockInternetList @Page int
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @block int=(SELECT BlockId FROM yys.MyBlock(N'İnternet'));
 IF @block IS NULL THROW 51015,N'İnternet yetkisi gerekli.',1;
 SELECT CONVERT(bit,0) AS Eligible;
 SELECT i.Id,i.[Version],i.AcceptedAt,i.TermsVersion,i.[Status],i.EndedAt,
 CONCAT(s.FirstName,N' ',s.LastName) AS StudentName,b.Label,p.StartAt,COUNT(*) OVER() AS Total
 INTO #Access FROM yys.InternetAccess i JOIN yys.Stay t ON t.Id=i.StayId JOIN yys.Student s ON s.Id=t.StudentId
 JOIN yys.vBeds b ON b.StayId=t.Id JOIN yys.Placement p ON p.Id=b.PlacementId
 WHERE b.BlockId=@block AND i.EndedAt IS NULL
 ORDER BY CASE WHEN i.EndedAt IS NULL THEN 0 ELSE 1 END,i.Id DESC
 OFFSET (CONVERT(bigint,@Page)-1)*15 ROWS FETCH NEXT 15 ROWS ONLY;
 SELECT Id,[Version],AcceptedAt,TermsVersion,[Status],EndedAt,StudentName,Label,Total FROM #Access ORDER BY Id DESC;
 SELECT e.InternetAccessId,e.[Status],e.EventAt,e.Reason FROM yys.InternetEvent e JOIN #Access i ON i.Id=e.InternetAccessId WHERE e.EventAt>=i.StartAt ORDER BY e.Id;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_BlockInternet @Status nvarchar(20),@Id int=NULL,@Version binary(8)=NULL,
 @Reason nvarchar(400)=NULL,@TermsVersion nvarchar(16)=NULL
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@actor int,@block int,@old nvarchar(20),@now datetime2(3),@current binary(8);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SET @now=yys.LocalNow();
  IF @Status IS NULL THROW 51004,N'Durum gerekli.',1;
  SELECT @actor=ActorId,@block=BlockId FROM yys.MyBlock(N'İnternet');
  IF @block IS NULL THROW 51015,N'İnternet yetkisi gerekli.',1;
   SELECT @old=i.[Status],@current=i.[Version] FROM yys.InternetAccess i WITH(UPDLOCK,HOLDLOCK)
   JOIN yys.vBeds b ON b.StayId=i.StayId WHERE i.Id=@Id AND b.BlockId=@block;
   IF @current IS NULL THROW 51015,N'Bu internet kaydına erişiminiz yok.',1;
   IF @Version IS NULL OR @Version<>@current THROW 51003,N'Erişim kaydı değişti.',1;
   IF NULLIF(LTRIM(RTRIM(@Reason)),N'') IS NULL OR @TermsVersion IS NOT NULL THROW 51004,N'Gerekçenizi girin.',1;
   IF NOT ((@old=N'Bekliyor' AND @Status IN(N'Etkin',N'Reddedildi')) OR
           (@old=N'Etkin' AND @Status IN(N'Askıda',N'İptal')) OR (@old=N'Askıda' AND @Status IN(N'Etkin',N'İptal')))
      THROW 51009,N'Erişim durumu uygun değil.',1;
   UPDATE yys.InternetAccess SET [Status]=@Status,EndedAt=CASE WHEN @Status IN(N'İptal',N'Reddedildi') THEN @now END WHERE Id=@Id;
  INSERT yys.InternetEvent(InternetAccessId,AccountId,[Status],Reason,EventAt) VALUES(@Id,@actor,@Status,@Reason,@now);
  COMMIT;
  SELECT @Id AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
