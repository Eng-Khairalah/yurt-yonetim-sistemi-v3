-- M06 • Gece yarısındaki gerçek atama sınırını yalnız yalıtılmış kurgu üzerinde sına.
IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]_%' OR NOT EXISTS (
    SELECT 1 FROM sys.extended_properties WHERE [class]=0 AND [name]=N'YYS.Project'
      AND CONVERT(nvarchar(128),[value])=N'yurt-v3:67ac3c4d:'+DB_NAME()
) THROW 51986,N'Yalıtılmış test hedefi gerekli.',1;
IF @@TRANCOUNT<>0 OR (@@OPTIONS & 2)<>0 THROW 51986,N'Yeni bağlantı gerekli.',2;
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @today date=CONVERT(date,yys.LocalNow());
DECLARE @yesterday date=DATEADD(day,-1,@today),@tomorrow date=DATEADD(day,1,@today);
DECLARE @edge datetime2(3)=@today,@start datetime2(3)=DATEADD(minute,-1,CONVERT(datetime2(3),@today));
DECLARE @tag nvarchar(12)=N'M6'+LEFT(REPLACE(CONVERT(nvarchar(36),NEWID()),N'-',N''),10);
DECLARE @prior TABLE(Bina nvarchar(12),Oda nvarchar(12),KalanOgrenci int);
DECLARE @now TABLE(Bina nvarchar(12),Oda nvarchar(12),KalanOgrenci int);
DECLARE @omitted TABLE(Bina nvarchar(12),Oda nvarchar(12),KalanOgrenci int);
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT yys.Block(Code,[Name]) VALUES(@tag,N'Gün sınırı');
    DECLARE @block int=SCOPE_IDENTITY();
    INSERT yys.Room(BlockId,[Number]) VALUES(@block,N'101'),(@block,N'102');
    INSERT yys.Bed(RoomId,Code) SELECT Id,N'01' FROM yys.Room WHERE BlockId=@block;
    DECLARE @first int=(SELECT BedId FROM yys.vBeds WHERE BlockId=@block AND RoomNumber=N'101');
    DECLARE @last int=(SELECT BedId FROM yys.vBeds WHERE BlockId=@block AND RoomNumber=N'102');
    INSERT yys.Student([Number],FirstName,LastName,BirthDate) VALUES(@tag,N'Ekin',N'Örnek','20040229');
    DECLARE @student int=SCOPE_IDENTITY();
    INSERT yys.Stay(StudentId,StartAt) VALUES(@student,@start);
    DECLARE @stay int=SCOPE_IDENTITY();
    INSERT yys.Placement(StayId,BedId,StartAt,EndAt)
        VALUES(@stay,@first,@start,@edge),(@stay,@last,@edge,NULL);

    INSERT @prior EXEC yys.usp_Report @yesterday,@block;
    INSERT @now EXEC yys.usp_Report @today,@block;
    INSERT @omitted EXEC yys.usp_Report @BlockId=@block;
    IF (SELECT COUNT(*) FROM @prior)<>2 OR (SELECT COUNT(*) FROM @now)<>2
       OR NOT EXISTS(SELECT 1 FROM @prior WHERE Bina=@tag AND Oda=N'101' AND KalanOgrenci=1)
       OR NOT EXISTS(SELECT 1 FROM @prior WHERE Bina=@tag AND Oda=N'102' AND KalanOgrenci=0)
       OR NOT EXISTS(SELECT 1 FROM @now WHERE Bina=@tag AND Oda=N'101' AND KalanOgrenci=0)
       OR NOT EXISTS(SELECT 1 FROM @now WHERE Bina=@tag AND Oda=N'102' AND KalanOgrenci=1)
       OR (SELECT COUNT(*) FROM @omitted)<>2
       OR EXISTS(SELECT * FROM @now EXCEPT SELECT * FROM @omitted)
        THROW 51986,N'Gün sınırı veya varsayılan gün uyuşmuyor.',3;
    ROLLBACK;
END TRY
BEGIN CATCH
    IF XACT_STATE()<>0 ROLLBACK;
    THROW;
END CATCH;
IF EXISTS(SELECT 1 FROM yys.Block WHERE Code=@tag)
   OR EXISTS(SELECT 1 FROM yys.Student WHERE [Number]=@tag)
    THROW 51986,N'Geçici kurgu geri alınmadı.',4;
BEGIN TRY
    EXEC yys.usp_Report @tomorrow;
    THROW 51986,N'Yarın için rapor alındı.',5;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER()<>51026 OR @@TRANCOUNT<>0 OR XACT_STATE()<>0 THROW;
END CATCH;
BEGIN TRY
    EXEC yys.usp_Report @AsOf='99991231';
    THROW 51986,N'Tarih üst sınırı kabul edildi.',6;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER()<>51026 OR @@TRANCOUNT<>0 OR XACT_STATE()<>0 THROW;
END CATCH;
PRINT N'M06 • Dün, bugün, belirtilmeyen gün ve tam gece yarısı doğrulandı. Yarın ve üst sınır 51026 ile reddedildi.';
