IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]%' OR @@TRANCOUNT<>0
    THROW 51971,N'Yalıtılmış bağlantı gerekli.',1;
DECLARE @id int,@v binary(8);
SELECT TOP(1) @id=Id,@v=[Version] FROM yys.vActiveIdentity WHERE [Role]=N'Öğrenci';
EXEC sys.sp_set_session_context N'AccountId',@id;
EXEC sys.sp_set_session_context N'AccountVersion',@v;
EXECUTE AS USER=N'YysApp';
BEGIN TRY
    EXEC yys.usp_ReviewQueue;
    THROW 51971,N'Öğrenci inceleme verisine erişti.',2;
END TRY BEGIN CATCH
    IF ERROR_NUMBER()<>51015 THROW;
END CATCH;
REVERT;
SELECT TOP(1) @id=Id,@v=[Version] FROM yys.vActiveIdentity WHERE [Role]=N'Yönetici';
EXEC sys.sp_set_session_context N'AccountId',@id;
EXEC sys.sp_set_session_context N'AccountVersion',@v;
DECLARE @n int=(SELECT COUNT(*) FROM yys.LeaveRequest WHERE [Status]=N'Bekliyor');
DECLARE @rows TABLE(Kind nvarchar(20),Id int,StudentId int,EventAt datetime2(3),[Status] nvarchar(24),
    Detail nvarchar(max),Decision nvarchar(max),ProgramId int,StudentName nvarchar(150),[Number] nvarchar(20),Total int);
EXECUTE AS USER=N'YysApp';
INSERT @rows EXEC yys.usp_ReviewQueue N'İzin',0,1;
IF @n=0 OR (SELECT COUNT(*) FROM @rows)<>IIF(@n>12,12,@n)
 OR EXISTS(SELECT 1 FROM @rows WHERE Total<>@n OR [Status]<>N'Bekliyor' OR Kind<>N'İzin')
    THROW 51971,N'Bekleyen izinler eşleşmedi.',3;
DELETE @rows;
INSERT @rows EXEC yys.usp_ReviewQueue NULL,1,1;
IF EXISTS(SELECT 1 FROM @rows WHERE [Status] IN(N'Taslak',N'Bekliyor',N'Alındı',N'İşlemde'))
    THROW 51971,N'Geçmişte açık istek var.',4;
REVERT;
SELECT @n AS BekleyenIzin,COUNT(*) AS GecmisSayfasi FROM @rows;
