CREATE OR ALTER PROCEDURE yys.usp_Student
 @Number nvarchar(20), @FirstName nvarchar(60), @LastName nvarchar(60), @BirthDate date, @Phone nvarchar(24)=NULL, @Id int=NULL, @Version binary(8)=NULL
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@Result int,@now datetime2(3);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SET @now=yys.LocalNow();
  IF @Id IS NULL
  BEGIN
   INSERT yys.[Student]([Number],[FirstName],[LastName],[BirthDate],[Phone]) VALUES(@Number,@FirstName,@LastName,@BirthDate,@Phone);
   SET @Result=SCOPE_IDENTITY();
  END
  ELSE
  BEGIN
   IF NOT EXISTS(SELECT 1 FROM yys.[Student] WHERE Id=@Id) THROW 51001,N'Kayıt bulunamadı.',1;
   UPDATE yys.[Student] SET [Number]=@Number,[FirstName]=@FirstName,[LastName]=@LastName,[BirthDate]=@BirthDate,[Phone]=@Phone WHERE Id=@Id AND [Version]=@Version;
   IF @@ROWCOUNT<>1 THROW 51003,N'Kayıt başka bir kullanıcı tarafından değiştirildi.',1;
   SET @Result=@Id;
  END
  INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action]) VALUES(TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')),N'Student',@Result,IIF(@Id IS NULL,N'INSERT',N'UPDATE'));
  COMMIT;
  SELECT @Result AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Block
 @Code nvarchar(12), @Name nvarchar(80), @Id int=NULL
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@Result int,@now datetime2(3);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SET @now=yys.LocalNow();
  IF @Id IS NULL
  BEGIN
   INSERT yys.[Block]([Code],[Name]) VALUES(@Code,@Name);
   SET @Result=SCOPE_IDENTITY();
  END
  ELSE
  BEGIN
   IF NOT EXISTS(SELECT 1 FROM yys.[Block] WHERE Id=@Id) THROW 51001,N'Kayıt bulunamadı.',1;
   UPDATE yys.[Block] SET [Code]=@Code,[Name]=@Name WHERE Id=@Id;
   IF @@ROWCOUNT<>1 THROW 51003,N'Kayıt başka bir kullanıcı tarafından değiştirildi.',1;
   SET @Result=@Id;
  END
  INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action]) VALUES(TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')),N'Block',@Result,IIF(@Id IS NULL,N'INSERT',N'UPDATE'));
  COMMIT;
  SELECT @Result AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Room
 @BlockId int, @Number nvarchar(12), @Enabled bit=1, @Id int=NULL, @Version binary(8)=NULL
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@Result int,@now datetime2(3);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SET @now=yys.LocalNow();
  IF @Id IS NULL
  BEGIN
   INSERT yys.[Room]([BlockId],[Number],[Enabled]) VALUES(@BlockId,@Number,@Enabled);
   SET @Result=SCOPE_IDENTITY();
  END
  ELSE
  BEGIN
   IF NOT EXISTS(SELECT 1 FROM yys.[Room] WHERE Id=@Id) THROW 51001,N'Kayıt bulunamadı.',1;
   UPDATE yys.[Room] SET [BlockId]=@BlockId,[Number]=@Number,[Enabled]=@Enabled WHERE Id=@Id AND [Version]=@Version;
   IF @@ROWCOUNT<>1 THROW 51003,N'Kayıt başka bir kullanıcı tarafından değiştirildi.',1;
   SET @Result=@Id;
  END
  COMMIT;
  SELECT @Result AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Bed
 @RoomId int, @Code nvarchar(12), @Enabled bit=1, @Id int=NULL, @Version binary(8)=NULL
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@Result int,@now datetime2(3);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SET @now=yys.LocalNow();
  IF @Id IS NULL
  BEGIN
   INSERT yys.[Bed]([RoomId],[Code],[Enabled]) VALUES(@RoomId,@Code,@Enabled);
   SET @Result=SCOPE_IDENTITY();
  END
  ELSE
  BEGIN
   IF NOT EXISTS(SELECT 1 FROM yys.[Bed] WHERE Id=@Id) THROW 51001,N'Kayıt bulunamadı.',1;
   UPDATE yys.[Bed] SET [RoomId]=@RoomId,[Code]=@Code,[Enabled]=@Enabled WHERE Id=@Id AND [Version]=@Version;
   IF @@ROWCOUNT<>1 THROW 51003,N'Kayıt başka bir kullanıcı tarafından değiştirildi.',1;
   SET @Result=@Id;
  END
  COMMIT;
  SELECT @Result AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Staff
 @Code nvarchar(20), @Name nvarchar(100), @Id int=NULL
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@Result int,@now datetime2(3);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SET @now=yys.LocalNow();
  IF @Id IS NULL
  BEGIN
   INSERT yys.[Staff]([Code],[Name]) VALUES(@Code,@Name);
   SET @Result=SCOPE_IDENTITY();
  END
  ELSE
  BEGIN
   IF NOT EXISTS(SELECT 1 FROM yys.[Staff] WHERE Id=@Id) THROW 51001,N'Kayıt bulunamadı.',1;
   UPDATE yys.[Staff] SET [Code]=@Code,[Name]=@Name WHERE Id=@Id;
   IF @@ROWCOUNT<>1 THROW 51003,N'Kayıt başka bir kullanıcı tarafından değiştirildi.',1;
   SET @Result=@Id;
  END
  INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action]) VALUES(TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')),N'Staff',@Result,IIF(@Id IS NULL,N'INSERT',N'UPDATE'));
  COMMIT;
  SELECT @Result AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Duty
 @Name nvarchar(80), @Id int=NULL
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@Result int,@now datetime2(3);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SET @now=yys.LocalNow();
  IF @Id IS NULL
  BEGIN
   INSERT yys.[Duty]([Name]) VALUES(@Name);
   SET @Result=SCOPE_IDENTITY();
  END
  ELSE
  BEGIN
   IF NOT EXISTS(SELECT 1 FROM yys.[Duty] WHERE Id=@Id) THROW 51001,N'Kayıt bulunamadı.',1;
   UPDATE yys.[Duty] SET [Name]=@Name WHERE Id=@Id;
   IF @@ROWCOUNT<>1 THROW 51003,N'Kayıt başka bir kullanıcı tarafından değiştirildi.',1;
   SET @Result=@Id;
  END
  INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action]) VALUES(TRY_CONVERT(int,SESSION_CONTEXT(N'AccountId')),N'Duty',@Result,IIF(@Id IS NULL,N'INSERT',N'UPDATE'));
  COMMIT;
  SELECT @Result AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_Assign
 @StaffId int, @DutyId int, @StartAt datetime2(3), @EndAt datetime2(3)
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@Result int,@now datetime2(3);
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  SET @now=yys.LocalNow();
  IF @StartAt>=@EndAt THROW 51004,N'Bitiş başlangıçtan sonra olmalı.',1;
  IF EXISTS(SELECT 1 FROM yys.StaffDuty WITH(UPDLOCK,HOLDLOCK) WHERE StaffId=@StaffId AND StartAt<@EndAt AND EndAt>@StartAt) THROW 51007,N'Görevler çakışıyor.',1;
  INSERT yys.StaffDuty(StaffId,DutyId,StartAt,EndAt) VALUES(@StaffId,@DutyId,@StartAt,@EndAt);
  SET @Result=SCOPE_IDENTITY();
  COMMIT;
  SELECT @Result AS Id;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
