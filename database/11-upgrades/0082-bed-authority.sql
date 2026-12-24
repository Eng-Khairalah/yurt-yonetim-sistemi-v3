-- Oda ve yatak tanımları yurt müdürüne aittir. Yerleştirme yetkisi değişmez.
CREATE OR ALTER PROCEDURE yys.usp_RequireWrite
    @Policy nvarchar(20), @Actor int OUTPUT,
    @TargetBlockId int=NULL, @TargetStudentId int=NULL, @DestinationBlockId int=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT<>1 OR XACT_STATE()<>1 OR
       ISNULL(APPLOCK_MODE(N'public',N'yys:write',N'Transaction'),N'NoLock')<>N'Exclusive'
        THROW 51011,N'Yazma işlemi ve kilit gerekli.',1;
    DECLARE @role nvarchar(16),@student int,@block int,@leave bit,@move bit;
    SET @Actor=NULL;
    SELECT @Actor=Id,@role=[Role],@student=StudentId,@block=BlockId,
           @leave=CanDecideLeave,@move=CanDecideMove
    FROM yys.ActiveSession();
    IF @Actor IS NULL THROW 51015,N'Oturum değişti. Yeniden giriş yapın.',1;
    IF @role=N'Yönetici' AND @Policy IN(N'Yönetim',N'Yatak',N'Kayıt',N'Ayrılış',N'İzin kararı',N'Taşıma kararı') RETURN;
    IF @role=N'Öğrenci' AND @Policy=N'Öğrenci' AND @student=@TargetStudentId RETURN;
    IF @role=N'Bina Müdürü' AND @block=@TargetBlockId AND (
        @Policy IN(N'Kayıt',N'Ayrılış')
        OR (@Policy=N'İzin kararı' AND @leave=1)
        OR (@Policy=N'Taşıma kararı' AND @move=1 AND @block=@DestinationBlockId)
    ) RETURN;
    THROW 51015,N'Bu işlem için yetkiniz yok.',1;
END;
GO
