-- Yetki konaklamaya bağlıdır. Oda değiştiğinde yeni etkin yerleştirme üzerinden doğrulanır.
CREATE OR ALTER PROCEDURE yys.usp_InternetList @Page int
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @actor int,@student int,@role nvarchar(16);
 SELECT @actor=Id,@student=StudentId,@role=[Role] FROM yys.ActiveSession() WHERE [Role] IN(N'Yönetici',N'Öğrenci');
 IF @actor IS NULL THROW 51015,N'Erişim yok.',1;
 SELECT CONVERT(bit,IIF(EXISTS(SELECT 1 FROM yys.vBeds WHERE StudentId=@student)
 AND NOT EXISTS(SELECT 1 FROM yys.InternetAccess i JOIN yys.Stay s ON s.Id=i.StayId WHERE s.StudentId=@student AND i.EndedAt IS NULL),1,0)) AS Eligible;
 SELECT i.Id,i.[Version],i.AcceptedAt,i.TermsVersion,i.[Status],i.EndedAt,
 CONCAT(s.FirstName,N' ',s.LastName) AS StudentName,b.Label,COUNT(*) OVER() AS Total
 INTO #Access FROM yys.InternetAccess i JOIN yys.Stay t ON t.Id=i.StayId JOIN yys.Student s ON s.Id=t.StudentId
 LEFT JOIN yys.vBeds b ON b.StayId=t.Id
 WHERE @role=N'Yönetici' OR t.StudentId=@student
 ORDER BY CASE WHEN i.EndedAt IS NULL THEN 0 ELSE 1 END,i.Id DESC
 OFFSET (CONVERT(bigint,@Page)-1)*15 ROWS FETCH NEXT 15 ROWS ONLY;
 SELECT * FROM #Access ORDER BY CASE WHEN EndedAt IS NULL THEN 0 ELSE 1 END,Id DESC;
 SELECT e.InternetAccessId,e.[Status],e.EventAt,e.Reason FROM yys.InternetEvent e JOIN #Access i ON i.Id=e.InternetAccessId ORDER BY e.Id;
END;
GO
CREATE OR ALTER TRIGGER yys.tr_InternetEvent ON yys.InternetEvent AFTER INSERT AS
BEGIN
 SET NOCOUNT ON;
 INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
 SELECT AccountId,N'InternetAccess',InternetAccessId,[Status] FROM inserted;
 INSERT yys.Notification(AccountId,StudentId,StaffId,Topic,Message,CreatedAt)
 SELECT a.Id,a.StudentId,a.StaffId,N'İnternet',CONCAT(N'Demo erişimi #',e.InternetAccessId,N' · ',e.[Status]),e.EventAt
 FROM inserted e JOIN yys.InternetAccess i ON i.Id=e.InternetAccessId JOIN yys.Stay s ON s.Id=i.StayId
 JOIN yys.vActiveIdentity a ON a.StudentId=s.StudentId OR (e.[Status]=N'Bekliyor' AND a.[Role]=N'Yönetici');
END;
GO
CREATE OR ALTER TRIGGER yys.tr_InternetEnd ON yys.Stay AFTER UPDATE AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @ended TABLE(Id int,AtTime datetime2(3));
 UPDATE a SET EndedAt=s.EndAt,[Status]=N'Sona erdi'
 OUTPUT inserted.Id,inserted.EndedAt INTO @ended
 FROM yys.InternetAccess a JOIN inserted s ON s.Id=a.StayId WHERE a.EndedAt IS NULL AND s.EndAt IS NOT NULL;
 INSERT yys.InternetEvent(InternetAccessId,AccountId,[Status],Reason,EventAt)
 SELECT Id,TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')),N'Sona erdi',N'Konaklama kapandı.',AtTime FROM @ended;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Internet @Status nvarchar(20),@Id int=NULL,@Version binary(8)=NULL,
 @Reason nvarchar(400)=NULL,@TermsVersion nvarchar(16)=NULL
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@actor int,@student int,@old nvarchar(20),@stay int,@now datetime2(3),@current binary(8);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SET @now=yys.LocalNow();
  IF @Status IS NULL THROW 51004,N'Durum gerekli.',1;
  IF @Id IS NULL
  BEGIN
   SELECT @student=StudentId FROM yys.ActiveSession() WHERE [Role]=N'Öğrenci';
   IF @student IS NULL THROW 51015,N'Öğrenci erişimi gerekli.',1;
   EXEC yys.usp_RequireWrite N'Öğrenci',@actor OUTPUT,@TargetStudentId=@student;
   SELECT @stay=StayId FROM yys.vBeds WHERE StudentId=@student;
   IF @stay IS NULL OR @Version IS NOT NULL OR @Status<>N'Bekliyor' OR ISNULL(@TermsVersion,N'')<>N'demo-1'
     THROW 51004,N'Aktif yerleşim ve kullanım koşulu onayı gerekli.',1;
   INSERT yys.InternetAccess(StayId,AccountId,TermsVersion,AcceptedAt) VALUES(@stay,@actor,@TermsVersion,@now);
   SET @Id=SCOPE_IDENTITY();
   SET @Reason=N'Demo kullanım koşulları kabul edildi.';
  END
  ELSE
  BEGIN
   EXEC yys.usp_RequireWrite N'Yönetim',@actor OUTPUT;
   SELECT @old=i.[Status],@current=i.[Version] FROM yys.InternetAccess i WITH(UPDLOCK,HOLDLOCK)
   JOIN yys.vBeds b ON b.StayId=i.StayId WHERE i.Id=@Id AND i.EndedAt IS NULL;
   IF @current IS NULL OR @Version IS NULL OR @Version<>@current THROW 51003,N'Erişim kaydı değişti.',1;
   IF NULLIF(LTRIM(RTRIM(@Reason)),N'') IS NULL OR @TermsVersion IS NOT NULL THROW 51004,N'Gerekçenizi girin.',1;
   IF NOT ((@old=N'Bekliyor' AND @Status IN(N'Etkin',N'Reddedildi')) OR
           (@old=N'Etkin' AND @Status IN(N'Askıda',N'İptal')) OR (@old=N'Askıda' AND @Status IN(N'Etkin',N'İptal')))
      THROW 51009,N'Erişim durumu uygun değil.',1;
   UPDATE yys.InternetAccess SET [Status]=@Status,EndedAt=CASE WHEN @Status IN(N'İptal',N'Reddedildi') THEN @now END WHERE Id=@Id;
  END;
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
-- H02 • Önizleme ve kesin ayrılış aynı yetki ve sonuç kümesini kullanır.
-- Uygulama yardımcı yordamı çağıramaz. İşlemi ve kilidi dıştaki yordam yönetir.
CREATE OR ALTER PROCEDURE yys.usp_CheckOutFacts
    @StayId int, @At datetime2(3), @Facts nvarchar(max) OUTPUT, @Stamp binary(32) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @actor int=TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')), @role nvarchar(16);
    SELECT @role=[Role] FROM yys.Account WHERE Id=@actor AND Enabled=1;
    IF @role IS NULL OR @role NOT IN (N'Yönetici',N'Operasyon')
        THROW 51015,N'Bu işlem için yetkiniz yok.',1;

    -- Sıralı kimlik ve sürümler, toplam sayı aynı kalsa da izin değişimini yakalar.
    -- Zaman koşulu tr_Stay ile aynı. Saatin kendisi özetin parçası değildir.
    SET @Facts=(
        SELECT s.Id AS StayId,s.StudentId,s.StartAt,b.PlacementId,b.BedId,b.BlockId,
               b.BlockCode,b.RoomNumber,b.BedCode,b.Label,
               ISNULL(m.StayBalance,0) AS StayBalance,ISNULL(m.Balance,0) AS Balance,
               JSON_QUERY((
                   SELECT l.Id,l.[Status],l.StartAt,l.EndAt,CONVERT(binary(8),l.[Version]) AS [Version]
                   FROM yys.LeaveRequest l
                   WHERE l.StayId=s.Id AND (l.[Status] IN (N'Taslak',N'Bekliyor')
                         OR (l.[Status]=N'Onaylandı' AND l.EndAt>@At))
                   ORDER BY l.Id FOR JSON PATH
               )) AS Leaves,
               (SELECT Id FROM yys.MoveRequest WHERE PlacementId=b.PlacementId AND ClosedAt IS NULL) AS MoveId,
               (SELECT CONVERT(varchar(18),[Version],1) FROM yys.MoveRequest WHERE PlacementId=b.PlacementId AND ClosedAt IS NULL) AS MoveVersion,
               (SELECT [Status] FROM yys.InternetAccess WHERE StayId=s.Id AND EndedAt IS NULL) AS InternetStatus,
               (SELECT CONVERT(varchar(18),[Version],1) FROM yys.InternetAccess WHERE StayId=s.Id AND EndedAt IS NULL) AS InternetVersion
        FROM yys.Stay s
        JOIN yys.vBeds b ON b.StayId=s.Id
        CROSS APPLY (
            SELECT SUM(CASE WHEN v.StayId=@StayId THEN v.Balance ELSE 0 END) AS StayBalance,
                   SUM(v.Balance) AS Balance
            FROM yys.vBalances v WHERE v.StudentId=s.StudentId
        ) m
        WHERE s.Id=@StayId AND s.EndAt IS NULL
        FOR JSON PATH,WITHOUT_ARRAY_WRAPPER
    );
    IF NULLIF(@Facts,N'') IS NULL THROW 51003,N'Konaklama veya yerleştirme güncel değil.',1;
    SET @Stamp=HASHBYTES('SHA2_256',CONCAT(DB_NAME(),N'|',@actor,N'|',@role,N'|',@Facts));
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_LocalDeparture
    @PlacementId int, @Commit bit=0, @Reason nvarchar(400)=NULL, @Preview varbinary(max)=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @lock int,@actor int,@block int,@stay int,@now datetime2(3),@label nvarchar(512),
                @name nvarchar(256),@count int,@review bit,@stamp binary(32),@version binary(8);
        EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
        IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
        SELECT @block=BlockId,@version=[Version] FROM yys.ActiveSession() WHERE [Role]=N'Bina Müdürü';
        IF @block IS NULL THROW 51015,N'Bina yetkisi gerekli.',1;
        SELECT @stay=v.StayId,@label=v.Label,@name=CONCAT(s.FirstName,N' ',s.LastName)
        FROM yys.vBeds v JOIN yys.Student s ON s.Id=v.StudentId
        WHERE v.PlacementId=@PlacementId AND v.BlockId=@block;
        IF @stay IS NULL THROW 51015,N'Yetkili olduğunuz bir yerleştirme seçin.',1;
        EXEC yys.usp_RequireWrite N'Ayrılış',@actor OUTPUT,@TargetBlockId=@block;
        IF EXISTS(SELECT 1 FROM yys.DepartureRequest WHERE PlacementId=@PlacementId)
            THROW 51009,N'Talep zaten iletildi.',1;
        SET @now=yys.LocalNow();
        SET @review=IIF(EXISTS(SELECT 1 FROM yys.vBalances WHERE StayId=@stay AND Balance>0),1,0);
        DECLARE @leaves nvarchar(max)=(SELECT Id,[Version] FROM yys.LeaveRequest WHERE StayId=@stay
            AND ([Status] IN(N'Taslak',N'Bekliyor') OR ([Status]=N'Onaylandı' AND EndAt>@now))
            ORDER BY Id FOR JSON PATH);
        SELECT @count=COUNT(*) FROM OPENJSON(@leaves);
        DECLARE @move nvarchar(max)=(SELECT Id,[Version] FROM yys.MoveRequest WHERE PlacementId=@PlacementId AND ClosedAt IS NULL FOR JSON PATH);
        DECLARE @access nvarchar(max)=(SELECT Id,[Version] FROM yys.InternetAccess WHERE StayId=@stay AND EndedAt IS NULL FOR JSON PATH);
        SET @stamp=HASHBYTES('SHA2_256',CONCAT(DB_NAME(),N'|',@actor,N'|',CONVERT(varchar(18),@version,1),
            N'|',@PlacementId,N'|',@name,N'|',@label,N'|',@leaves,N'|',@move,N'|',@access,N'|',@review));
        IF @Commit=0
        BEGIN
            COMMIT;
            SELECT @name AS [Name],@label AS Label,@count AS LeaveCount,CONVERT(bit,IIF(EXISTS(SELECT 1 FROM OPENJSON(@move)),1,0)) AS PendingMove,CONVERT(bit,IIF(EXISTS(SELECT 1 FROM OPENJSON(@access)),1,0)) AS HasInternet,@review AS NeedsReview,@stamp AS Stamp;
            RETURN;
        END;
        IF @Preview IS NULL OR DATALENGTH(@Preview)<>32 OR @Preview<>@stamp
            THROW 51003,N'Önizlemeyi yenileyin.',1;
        IF NULLIF(LTRIM(RTRIM(@Reason)),N'') IS NULL THROW 51004,N'Gerekçe gerekli.',1;
        INSERT yys.DepartureRequest(PlacementId,AccountId,Reason,RequestedAt,Escalated,ClosedAt,ClosedBy,Outcome)
        VALUES(@PlacementId,@actor,@Reason,@now,@review,IIF(@review=0,@now,NULL),
            IIF(@review=0,@actor,NULL),IIF(@review=0,N'Ayrıldı',NULL));
        DECLARE @id int=SCOPE_IDENTITY();
        INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
        VALUES(@actor,N'DepartureRequest',@id,IIF(@review=1,N'İletildi',N'Ayrıldı'));
        IF @review=0
        BEGIN
            UPDATE yys.Placement SET EndAt=@now WHERE Id=@PlacementId AND EndAt IS NULL;
            IF @@ROWCOUNT<>1 THROW 51003,N'Yerleştirme değişti.',1;
            UPDATE yys.Stay SET EndAt=@now WHERE Id=@stay AND EndAt IS NULL;
            IF @@ROWCOUNT<>1 THROW 51003,N'Konaklama değişti.',1;
        END;
        COMMIT;
        SELECT @id AS Id,@review AS Pending;
    END TRY
    BEGIN CATCH
        IF XACT_STATE()<>0 ROLLBACK;
        THROW;
    END CATCH
END;
GO
