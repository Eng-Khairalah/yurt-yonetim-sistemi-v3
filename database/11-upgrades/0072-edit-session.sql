-- Altı ana kayıt yordamı aynı işlem kilidi altında güncel müdürü doğrular.
CREATE OR ALTER PROCEDURE yys.usp_EditActor
    @Entity sysname, @Actor int OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>1 THROW 51011,N'Düzenleme işlemi gerekli.',1;
    DECLARE @lock int;
    EXEC @lock=sys.sp_getapplock @Resource=N'yys:write', @LockMode='Exclusive',
        @LockOwner='Transaction', @LockTimeout=10000;
    IF @lock<0 THROW 51014,N'İşlem kilidi alınamadı.',1;
    IF @Entity IS NULL OR @Entity NOT IN (N'Student',N'Block',N'Room',N'Bed',N'Staff',N'Duty')
        THROW 51015,N'Geçersiz düzenleme türü.',1;
    EXEC yys.usp_RequireWrite N'Yönetim',@Actor OUTPUT;
END;
GO
DENY EXECUTE ON OBJECT::yys.usp_EditActor TO YysApp;
GO
