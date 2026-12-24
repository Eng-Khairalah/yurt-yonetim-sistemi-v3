-- M03 • Çakışan kısa kodlar ve ayraç içeren kodlar kimliklerini korumalı.
IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]_%' OR NOT EXISTS (
    SELECT 1 FROM sys.extended_properties WHERE [class]=0 AND [name]=N'YYS.Project'
    AND CONVERT(nvarchar(128),[value])=N'yurt-v3:67ac3c4d:'+DB_NAME()
) THROW 51964,N'Yalıtılmış test hedefi gerekli.',1;
IF @@TRANCOUNT<>0 OR (@@OPTIONS & 2)<>0 THROW 51964,N'Ayrı bağlantı gerekli.',2;
SET XACT_ABORT ON;

IF yys.LocationLabel(N'A',N'101',NULL)<>N'A / 101'
   OR yys.LocationLabel(N'A1',N'01',NULL)<>N'A1 / 01'
   OR yys.LocationLabel(N'A/B',N'C\1',N'0/2')<>N'A\/B / C\\1 / 0\/2'
   OR yys.LocationLabel(N'A / B',N'C',N'D')=yys.LocationLabel(N'A',N'B / C',N'D')
   OR DATALENGTH(yys.LocationLabel(REPLICATE(N'/',12),REPLICATE(N'\',12),REPLICATE(N'/',12)))<>156
    THROW 51964,N'Konum ayracı veya uzunluğu hatalı.',3;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT yys.[Block](Code,[Name]) VALUES(N'A',N'Deneme'),(N'A1',N'Deneme 1');
    INSERT yys.Room(BlockId,[Number])
        SELECT Id,CASE Code WHEN N'A' THEN N'101' ELSE N'01' END
        FROM yys.[Block] WHERE Code IN (N'A',N'A1');
    INSERT yys.Bed(RoomId,Code)
        SELECT r.Id,N'02' FROM yys.Room r JOIN yys.[Block] k ON k.Id=r.BlockId
        WHERE k.Code IN (N'A',N'A1');
    IF (SELECT COUNT(DISTINCT Label) FROM yys.vBeds
        WHERE Label IN (N'A / 101 / 02',N'A1 / 01 / 02'))<>2
       OR EXISTS (SELECT 1 FROM yys.vBeds WHERE Label=N'A101-02')
        THROW 51964,N'Görünümde çakışan yatak etiketi bulundu.',4;
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK;
    THROW;
END CATCH;
PRINT N'M03 • Oda ve yatak bileşenleri doğrulandı.';
