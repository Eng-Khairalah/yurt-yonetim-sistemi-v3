-- Önceki atamada açıkça geri alınan kararları aynı atama içinde koru.
;WITH H AS (
 SELECT *, LAG(CanDecideLeave) OVER(PARTITION BY AccountId ORDER BY Id) AS PrevLeave,
           LAG(CanDecideMove) OVER(PARTITION BY AccountId ORDER BY Id) AS PrevMove
 FROM yys.AccountAssignmentHistory
)
UPDATE a SET CanDecideLeave=IIF(v.DenyLeave=1,a.CanDecideLeave,1),
             CanDecideMove=IIF(v.DenyMove=1,a.CanDecideMove,1)
FROM yys.Account a
CROSS APPLY (SELECT TOP(1) AssignmentId FROM yys.BlockRights(a.Id)) r
OUTER APPLY (
 SELECT MAX(IIF(PrevLeave=1 AND CanDecideLeave=0,1,0)) DenyLeave,
        MAX(IIF(PrevMove=1 AND CanDecideMove=0,1,0)) DenyMove
 FROM H WHERE AccountId=a.Id AND Id>r.AssignmentId AND EventType=N'Yetki'
) v
WHERE a.[Role]=N'Bina Müdürü';
GO
-- Son atama dışındaki izinler, aynı binaya geri dönülse bile geçerli değildir.
CREATE OR ALTER FUNCTION yys.BlockRights(@AccountId int)
RETURNS TABLE AS RETURN
(
 SELECT h.Id AS AssignmentId,h.BlockId,s.Capability,ISNULL(d.Granted,CONVERT(bit,1)) AS Granted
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
CREATE OR ALTER PROCEDURE yys.usp_ManageAccount
    @Action nvarchar(20), @Id int=NULL, @Version binary(8)=NULL,
    @Username nvarchar(50)=NULL, @PasswordHash nvarchar(512)=NULL,
    @StaffId int=NULL, @StudentId int=NULL, @Role nvarchar(16)=NULL, @BlockId int=NULL,
    @CanDecideLeave bit=NULL, @CanDecideMove bit=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>0 THROW 51011,N'Dış işlem kabul edilmez.',1;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @lock int,@actor int,@current binary(8),@oldRole nvarchar(16),@oldBlock int,
                @enabled bit,@result int=@Id,@saved binary(8);
        EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',
            @LockOwner='Transaction',@LockTimeout=10000;
        IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
        EXEC yys.usp_RequireWrite N'Yönetim',@actor OUTPUT;
        IF @Action IS NULL OR @Action NOT IN(N'Yeni',N'Atama',N'Yetki',N'Askıya al',N'Etkinleştir',N'Parola')
            THROW 51004,N'Geçerli bir hesap işlemi seçin.',1;
        IF @Action IN(N'Yeni',N'Atama') AND (@Role IS NULL OR @Role NOT IN(N'Yönetici',N'Bina Müdürü',N'Öğrenci')
           OR (@Role=N'Bina Müdürü' AND @BlockId IS NULL) OR (@Role<>N'Bina Müdürü' AND @BlockId IS NOT NULL))
            THROW 51004,N'Rol ve bina seçimini kontrol edin.',1;
        IF @Action=N'Yeni'
        BEGIN
            IF @Id IS NOT NULL OR @Version IS NOT NULL OR @Username IS NULL OR @PasswordHash IS NULL
               OR @CanDecideLeave IS NOT NULL OR @CanDecideMove IS NOT NULL
                THROW 51004,N'Yeni hesap için kişi ve erişim bilgileri gerekli.',1;
            INSERT yys.Account(Username,PasswordHash,StaffId,StudentId,[Role],BlockId,CanDecideLeave,CanDecideMove)
            VALUES(@Username,@PasswordHash,@StaffId,@StudentId,@Role,@BlockId,IIF(@Role=N'Bina Müdürü',1,0),IIF(@Role=N'Bina Müdürü',1,0));
            SET @result=SCOPE_IDENTITY();
        END
        ELSE
        BEGIN
            IF @Id=@actor THROW 51015,N'Kendi hesabınızı yönetim ekranından değiştiremezsiniz.',1;
            IF @StaffId IS NOT NULL OR @StudentId IS NOT NULL OR @Username IS NOT NULL
                THROW 51004,N'Kişi bağı ve kullanıcı adı değiştirilemez.',1;
            SELECT @current=[Version],@oldRole=[Role],@oldBlock=BlockId,@enabled=Enabled
            FROM yys.Account WITH(UPDLOCK,HOLDLOCK) WHERE Id=@Id;
            IF @current IS NULL THROW 51001,N'Hesap bulunamadı.',1;
            IF @Version IS NULL OR @Version<>@current THROW 51003,N'Hesap değişti. Bilgileri yenileyin.',1;
            IF @Action=N'Atama'
            BEGIN
                IF @oldRole=N'Öğrenci' OR @Role=N'Öğrenci' THROW 51009,N'Öğrenci bağı değiştirilemez.',1;
                -- Yeni bina öncekinin karar yetkilerini miras almaz.
                IF EXISTS(SELECT @oldRole,@oldBlock EXCEPT SELECT @Role,@BlockId)
                    UPDATE yys.Account SET [Role]=@Role,BlockId=@BlockId,CanDecideLeave=IIF(@Role=N'Bina Müdürü',1,0),CanDecideMove=IIF(@Role=N'Bina Müdürü',1,0) WHERE Id=@Id;
            END
            ELSE IF @Action=N'Yetki'
            BEGIN
                IF @oldRole<>N'Bina Müdürü' OR @CanDecideLeave IS NULL OR @CanDecideMove IS NULL
                    THROW 51004,N'Bir bina müdürü ve iki bağımsız yetki seçin.',1;
                UPDATE yys.Account SET CanDecideLeave=@CanDecideLeave,CanDecideMove=@CanDecideMove
                WHERE Id=@Id AND (CanDecideLeave<>@CanDecideLeave OR CanDecideMove<>@CanDecideMove);
            END
            ELSE IF @Action=N'Parola'
            BEGIN
                IF @PasswordHash IS NULL THROW 51004,N'Yeni parola özeti gerekli.',1;
                UPDATE yys.Account SET PasswordHash=@PasswordHash
                WHERE Id=@Id AND CONVERT(varbinary(1024),PasswordHash)<>CONVERT(varbinary(1024),@PasswordHash);
            END
            ELSE IF @Action=N'Etkinleştir'
            BEGIN
                IF @oldRole IN(N'Operasyon',N'Muhasebe') THROW 51009,N'Önce geçerli bir rol atayın.',1;
                IF @enabled=0 UPDATE yys.Account SET Enabled=1 WHERE Id=@Id;
            END
            ELSE IF @enabled=1 UPDATE yys.Account SET Enabled=0 WHERE Id=@Id;
        END;
        SELECT @saved=[Version] FROM yys.Account WHERE Id=@result;
        COMMIT;
        SELECT @result AS Id,@saved AS [Version];
    END TRY
    BEGIN CATCH
        IF XACT_STATE()<>0 ROLLBACK;
        THROW;
    END CATCH
END;
GO
