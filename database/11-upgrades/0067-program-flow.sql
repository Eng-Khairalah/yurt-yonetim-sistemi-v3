CREATE OR ALTER FUNCTION yys.ProgramEligible(@ProgramId int,@StudentId int)
RETURNS TABLE AS RETURN (
 SELECT b.StudentId FROM yys.vBeds b WHERE b.StudentId=@StudentId AND
 (NOT EXISTS(SELECT 1 FROM yys.ProgramAudience x WHERE x.ProgramId=@ProgramId)
 OR EXISTS(SELECT 1 FROM yys.ProgramAudience x WHERE x.ProgramId=@ProgramId AND x.BlockId=b.BlockId))
);
GO
DENY SELECT ON OBJECT::yys.ProgramEligible TO YysApp;
GO
CREATE OR ALTER PROCEDURE yys.usp_Programs @Page int,@Mine bit=0,@Q nvarchar(100)=N'',@Filter nvarchar(20)=N'',@Id int=NULL
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @actor int,@student int,@now datetime2(3)=yys.LocalNow();
 SELECT @actor=Id,@student=StudentId FROM yys.ActiveSession() WHERE [Role] IN(N'Yönetici',N'Öğrenci');
 IF @actor IS NULL THROW 51015,N'Programlara erişim yok.',1;
 SELECT p.Id,p.[Name],p.Organizer,p.[Description],p.Location,p.StartsAt,p.OpensAt,p.ClosesAt,p.Capacity,p.[Status],p.[Version],
 p.Capacity-n.Taken AS Available,w.WindowState,m.AltText,COUNT(*) OVER() AS Total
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
 SELECT a.ProgramId,a.BlockId FROM yys.ProgramAudience a JOIN #Pages p ON p.Id=a.ProgramId WHERE @student IS NULL;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_ProgramPoster @Id int
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @actor int,@student int;
 SELECT @actor=Id,@student=StudentId FROM yys.ActiveSession() WHERE [Role] IN(N'Yönetici',N'Öğrenci');
 SELECT m.Png FROM yys.ProgramPoster m JOIN yys.Program p ON p.Id=m.ProgramId
 WHERE p.Id=@Id AND @actor IS NOT NULL AND
 (@student IS NULL OR (p.[Status]=N'Yayında' AND EXISTS(SELECT 1 FROM yys.ProgramEligible(p.Id,@student)))
 OR EXISTS(SELECT 1 FROM yys.ProgramApplication a WHERE a.ProgramId=p.Id AND a.StudentId=@student));
END;
GO
CREATE OR ALTER TRIGGER yys.tr_ProgramApplication ON yys.ProgramApplication AFTER INSERT,UPDATE AS
BEGIN
 SET NOCOUNT ON;
 INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
 SELECT COALESCE(ChangedBy,AccountId),N'ProgramApplication',Id,[Status] FROM inserted;
 INSERT yys.Notification(AccountId,StudentId,Topic,Message,CreatedAt)
 SELECT a.Id,a.StudentId,CONCAT(N'Katılım/',i.ProgramId),CONCAT(N'Program #',i.ProgramId,N' · ',i.[Status]),yys.LocalNow()
 FROM inserted i JOIN yys.vActiveIdentity a ON a.StudentId=i.StudentId;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_ProgramSave @Id int=NULL,@Version binary(8)=NULL,@Action nvarchar(20),
 @Name nvarchar(100)=NULL,@Organizer nvarchar(100)=NULL,@Description nvarchar(600)=NULL,@Location nvarchar(120)=NULL,
 @StartsAt datetime2(3)=NULL,@OpensAt datetime2(3)=NULL,@ClosesAt datetime2(3)=NULL,@Capacity int=NULL,
 @Blocks nvarchar(max)=NULL,@Png varbinary(max)=NULL,@AltText nvarchar(160)=NULL,@RemovePoster bit=0
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@actor int,@now datetime2(3),@current binary(8),@old nvarchar(20);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SET @now=yys.LocalNow();
  EXEC yys.usp_RequireWrite N'Yönetim',@actor OUTPUT;
  IF @Action IS NULL OR @Action NOT IN(N'Kaydet',N'Yayınla',N'İptal',N'Arşiv') THROW 51004,N'İşlem seçin.',1;
  IF @Id IS NOT NULL
  BEGIN
   SELECT @current=[Version],@old=[Status] FROM yys.Program WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id;
   IF @current IS NULL OR @Version IS NULL OR @Version<>@current THROW 51003,N'Program değişti.',1;
  END
  ELSE IF @Action<>N'Kaydet' OR @Version IS NOT NULL THROW 51004,N'Önce taslağı kaydedin.',1;
  IF @Action=N'Kaydet'
  BEGIN
   IF @old IN(N'İptal',N'Arşiv') OR ISNULL(ISJSON(@Blocks),0)<>1 THROW 51009,N'Program güncellenemez.',1;
   DECLARE @audience TABLE(Id int NOT NULL PRIMARY KEY);
   INSERT @audience SELECT CONVERT(int,value) FROM OPENJSON(@Blocks);
   IF @Id IS NOT NULL AND EXISTS(SELECT 1 FROM yys.ProgramApplication WHERE ProgramId=@Id)
     AND (EXISTS(SELECT Id FROM @audience EXCEPT SELECT BlockId FROM yys.ProgramAudience WHERE ProgramId=@Id)
     OR EXISTS(SELECT BlockId FROM yys.ProgramAudience WHERE ProgramId=@Id EXCEPT SELECT Id FROM @audience))
     THROW 51009,N'Başvurusu olan programın hedef kitlesi değişemez.',1;
   IF @Capacity<(SELECT COUNT(*) FROM yys.ProgramApplication WHERE ProgramId=@Id AND [Status]=N'Onaylandı')
    THROW 51002,N'Kontenjan onay sayısının altına düşemez.',1;
   IF @Id IS NULL
   BEGIN
    INSERT yys.Program(AccountId,[Name],Organizer,[Description],Location,StartsAt,OpensAt,ClosesAt,Capacity,CreatedAt)
    VALUES(@actor,@Name,@Organizer,@Description,@Location,@StartsAt,@OpensAt,@ClosesAt,@Capacity,@now);
    SET @Id=SCOPE_IDENTITY();
   END
   ELSE
   BEGIN
    IF @Png IS NULL AND (@RemovePoster=0 OR NOT EXISTS(SELECT 1 FROM yys.ProgramPoster WHERE ProgramId=@Id))
      AND NOT EXISTS(SELECT Id FROM @audience EXCEPT SELECT BlockId FROM yys.ProgramAudience WHERE ProgramId=@Id)
      AND NOT EXISTS(SELECT BlockId FROM yys.ProgramAudience WHERE ProgramId=@Id EXCEPT SELECT Id FROM @audience)
      AND EXISTS(SELECT 1 FROM yys.Program WHERE Id=@Id AND CONVERT(varbinary(200),[Name])=CONVERT(varbinary(200),@Name)
       AND CONVERT(varbinary(200),Organizer)=CONVERT(varbinary(200),@Organizer)
       AND CONVERT(varbinary(1200),[Description])=CONVERT(varbinary(1200),@Description)
       AND CONVERT(varbinary(240),Location)=CONVERT(varbinary(240),@Location)
       AND StartsAt=@StartsAt AND OpensAt=@OpensAt AND ClosesAt=@ClosesAt AND Capacity=@Capacity)
     BEGIN COMMIT; SELECT @Id AS Id; RETURN; END;
    UPDATE yys.Program SET [Name]=@Name,Organizer=@Organizer,[Description]=@Description,Location=@Location,
    StartsAt=@StartsAt,OpensAt=@OpensAt,ClosesAt=@ClosesAt,Capacity=@Capacity WHERE Id=@Id;
   END;
   DELETE FROM yys.ProgramAudience WHERE ProgramId=@Id AND BlockId NOT IN(SELECT Id FROM @audience);
   INSERT yys.ProgramAudience(ProgramId,BlockId) SELECT @Id,Id FROM @audience EXCEPT SELECT ProgramId,BlockId FROM yys.ProgramAudience WHERE ProgramId=@Id;
   IF @RemovePoster=1 OR @Png IS NOT NULL DELETE FROM yys.ProgramPoster WHERE ProgramId=@Id;
   IF @Png IS NOT NULL INSERT yys.ProgramPoster(ProgramId,AltText,Png) VALUES(@Id,@AltText,@Png);
  END
  ELSE
  BEGIN
   IF NOT ((@Action=N'Yayınla' AND @old=N'Taslak') OR (@Action=N'İptal' AND @old=N'Yayında')
    OR (@Action=N'Arşiv' AND (@old IN(N'İptal',N'Taslak') OR (@old=N'Yayında' AND EXISTS(SELECT 1 FROM yys.Program WHERE Id=@Id AND StartsAt<=@now)))))
    THROW 51009,N'Geçersiz program durumu.',1;
   UPDATE yys.Program SET [Status]=IIF(@Action=N'Yayınla',N'Yayında',@Action) WHERE Id=@Id;
   IF @Action=N'Yayınla'
    INSERT yys.Notification(AccountId,StudentId,Topic,Message,CreatedAt)
    SELECT a.Id,a.StudentId,CONCAT(N'Program/',@Id),CONCAT(N'Yeni program #',@Id),@now FROM yys.vActiveIdentity a
    WHERE a.StudentId IS NOT NULL AND EXISTS(SELECT 1 FROM yys.ProgramEligible(@Id,a.StudentId));
   IF @Action=N'İptal'
    UPDATE yys.ProgramApplication SET [Status]=N'İptal',ChangedBy=@actor,ChangedAt=@now,Reason=N'Program iptal edildi.'
    WHERE ProgramId=@Id AND [Status] IN(N'Bekliyor',N'Onaylandı');
  END;
  INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action]) VALUES(@actor,N'Program',@Id,@Action);
  COMMIT;
  SELECT @Id AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_ProgramApply @ProgramId int,@Action nvarchar(20),@Id int=NULL,@Version binary(8)=NULL,@Reason nvarchar(400)=NULL
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@actor int,@now datetime2(3),@current binary(8),@old nvarchar(20);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SET @now=yys.LocalNow();
  DECLARE @student int,@capacity int,@open datetime2(3),@close datetime2(3);
  SELECT @capacity=Capacity,@open=OpensAt,@close=ClosesAt FROM yys.Program WITH(UPDLOCK,HOLDLOCK)
  WHERE Id=@ProgramId AND [Status]=N'Yayında';
  IF @Action IS NULL OR @Action NOT IN(N'Başvur',N'Geri çekildi',N'Onaylandı',N'Reddedildi')
     THROW 51004,N'İşlem seçin.',1;
  IF @Action IN(N'Başvur',N'Geri çekildi')
  BEGIN
   SELECT @student=StudentId FROM yys.ActiveSession() WHERE [Role]=N'Öğrenci';
   IF @student IS NULL THROW 51015,N'Öğrenci gerekli.',1;
   EXEC yys.usp_RequireWrite N'Öğrenci',@actor OUTPUT,@TargetStudentId=@student;
  END
  ELSE EXEC yys.usp_RequireWrite N'Yönetim',@actor OUTPUT;
  IF @capacity IS NULL OR @now<@open OR @now>=@close THROW 51009,N'Başvuru dönemi açık değil.',1;
  IF @Action<>N'Başvur'
  BEGIN
   SELECT @current=[Version],@old=[Status],@student=StudentId FROM yys.ProgramApplication
    WHERE Id=@Id AND ProgramId=@ProgramId AND (@student IS NULL OR StudentId=@student);
   IF @current IS NULL THROW 51015,N'Başvuruya erişilemiyor.',1;
   IF @Version IS NULL OR @Version<>@current THROW 51003,N'Başvuru değişti.',1;
   IF @old<>N'Bekliyor' AND NOT (@Action=N'Geri çekildi' AND @old=N'Onaylandı') THROW 51009,N'Geçersiz durum.',1;
   IF NULLIF(LTRIM(RTRIM(@Reason)),N'') IS NULL THROW 51004,N'Gerekçe gerekli.',1;
  END;
  IF @Action IN(N'Başvur',N'Onaylandı')
  BEGIN
   IF NOT EXISTS(SELECT 1 FROM yys.ProgramEligible(@ProgramId,@student)) THROW 51015,N'Program uygun değil.',1;
   IF (SELECT COUNT(*) FROM yys.ProgramApplication WHERE ProgramId=@ProgramId AND [Status]=N'Onaylandı')>=@capacity
    THROW 51002,N'Kontenjan doldu.',1;
  END;
  IF @Action=N'Başvur'
  BEGIN
   IF @Id IS NOT NULL OR @Version IS NOT NULL THROW 51004,N'Geçersiz başvuru.',1;
   INSERT yys.ProgramApplication(ProgramId,StudentId,AccountId,AppliedAt) VALUES(@ProgramId,@student,@actor,@now);
   SET @Id=SCOPE_IDENTITY();
  END
  ELSE UPDATE yys.ProgramApplication SET [Status]=@Action,Reason=@Reason,ChangedBy=@actor,ChangedAt=@now WHERE Id=@Id;
  COMMIT;
  SELECT @Id AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
