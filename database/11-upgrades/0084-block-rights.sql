-- Son atama dışındaki izinler, aynı binaya geri dönülse bile geçerli değildir.
CREATE OR ALTER FUNCTION yys.BlockRights(@AccountId int)
RETURNS TABLE AS RETURN
(
 SELECT h.Id AS AssignmentId,h.BlockId,s.Capability,ISNULL(d.Granted,CONVERT(bit,0)) AS Granted
 FROM (
  SELECT TOP(1) Id,BlockId,[Role] FROM yys.AccountAssignmentHistory
  WHERE AccountId=@AccountId AND EventType IN(N'Atama',N'Oluşturma',N'Gözlem')
  ORDER BY Id DESC
 ) h JOIN yys.Account a ON a.Id=@AccountId AND a.BlockId=h.BlockId AND a.[Role]=h.[Role]
 CROSS JOIN (VALUES (N'Mali'),(N'Geçiş'),(N'Personel'),(N'Rapor'),(N'İnternet'),(N'Başvuru')) s(Capability)
 OUTER APPLY (SELECT TOP(1) Granted FROM yys.BlockDelegation
   WHERE AssignmentId=h.Id AND Capability=s.Capability ORDER BY Id DESC) d
 WHERE h.[Role]=N'Bina Müdürü'
);
GO
DENY SELECT ON OBJECT::yys.BlockRights TO YysApp;
GO
CREATE OR ALTER FUNCTION yys.MyBlock(@Capability nvarchar(20))
RETURNS TABLE AS RETURN
(
 SELECT s.Id AS ActorId,s.BlockId FROM yys.ActiveSession() s
 CROSS APPLY yys.BlockRights(s.Id) r
 WHERE s.[Role]=N'Bina Müdürü' AND r.BlockId=s.BlockId
   AND r.Capability=@Capability AND r.Granted=1
);
GO
DENY SELECT ON OBJECT::yys.MyBlock TO YysApp;
GO
CREATE OR ALTER PROCEDURE yys.usp_BlockRights @AccountId int=NULL
AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @user int,@role nvarchar(16);
 SELECT @user=Id,@role=[Role] FROM yys.ActiveSession();
 IF @user IS NULL OR (@AccountId IS NULL AND @role<>N'Bina Müdürü')
   OR (@AccountId IS NOT NULL AND @role<>N'Yönetici')
   THROW 51015,N'Yetki bilgisine erişilemiyor.',1;
 SELECT Capability,Granted FROM yys.BlockRights(ISNULL(@AccountId,@user)) ORDER BY Capability;
END;
GO
CREATE OR ALTER PROCEDURE yys.usp_SetBlockRight
 @AccountId int,@Version binary(8),@Capability nvarchar(20),@Granted bit
AS
BEGIN
 SET NOCOUNT ON;
 IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
 SET XACT_ABORT ON;
 BEGIN TRY
  BEGIN TRANSACTION;
  DECLARE @lock int,@actor int,@assignment int,@previous bit;
  EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
  IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
  EXEC yys.usp_RequireWrite N'Yönetim',@actor OUTPUT;
  IF NOT EXISTS(SELECT 1 FROM yys.Account WITH(UPDLOCK,HOLDLOCK) WHERE Id=@AccountId AND [Version]=@Version)
     THROW 51003,N'Hesap değişti.',1;
  SELECT @assignment=AssignmentId,@previous=Granted FROM yys.BlockRights(@AccountId) WHERE Capability=@Capability;
  IF @assignment IS NULL OR @Granted IS NULL OR @actor=@AccountId THROW 51004,N'Bina yetkisi geçersiz.',1;
  IF @previous<>@Granted
  BEGIN
    INSERT yys.BlockDelegation(AssignmentId,Capability,Granted,ActorAccountId)
      VALUES(@assignment,@Capability,@Granted,@actor);
    DECLARE @event int=SCOPE_IDENTITY();
    INSERT yys.AuditEvent(AccountId,Entity,RecordId,[Action])
      VALUES(@actor,N'BlockDelegation',@event,IIF(@Granted=1,N'Yetki verildi',N'Yetki geri alındı'));
    -- Hesap sürümünü değiştirerek açık oturumları sonlandır.
    UPDATE yys.Account SET Enabled=Enabled WHERE Id=@AccountId;
    INSERT yys.AccountAssignmentHistory(AccountId,AccountVersion,[Role],BlockId,CanDecideLeave,CanDecideMove,Enabled,EventType,ActorAccountId,ChangedAt)
    SELECT Id,[Version],[Role],BlockId,CanDecideLeave,CanDecideMove,Enabled,N'Yetki',@actor,yys.LocalNow()
    FROM yys.Account WHERE Id=@AccountId;
  END;
  SELECT [Version] FROM yys.Account WHERE Id=@AccountId;
  COMMIT;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK;
  THROW;
 END CATCH
END;
GO
