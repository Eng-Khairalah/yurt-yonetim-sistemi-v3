-- Konum kimliği değişmez. Görüntüleme sırasında bileşen içindeki ters eğik çizgi ve ayraç kaçırılır.
-- Üç adet 12 karakterlik kod en çok 72 birim, iki ayraç toplam 6 birim tutar.
CREATE OR ALTER FUNCTION yys.LocationLabel(
    @Block nvarchar(12), @Room nvarchar(12), @Bed nvarchar(12)
) RETURNS nvarchar(78) WITH SCHEMABINDING AS
BEGIN
    RETURN CONVERT(nvarchar(78), CONCAT(
        REPLACE(REPLACE(@Block, N'\', N'\\'), N'/', N'\/'), N' / ',
        REPLACE(REPLACE(@Room, N'\', N'\\'), N'/', N'\/'),
        CASE WHEN @Bed IS NOT NULL THEN CONCAT(N' / ',
            REPLACE(REPLACE(@Bed, N'\', N'\\'), N'/', N'\/')) END
    ));
END;
GO
CREATE OR ALTER VIEW yys.vBeds AS
SELECT b.Id BedId,r.Id RoomId,k.Id BlockId,k.Code BlockCode,r.[Number] RoomNumber,b.Code BedCode,
 yys.LocationLabel(k.Code,r.[Number],b.Code) Label,
 CONVERT(bit,CASE WHEN b.Enabled=1 AND r.Enabled=1 THEN 1 ELSE 0 END) Enabled,
 CASE WHEN b.Enabled=0 OR r.Enabled=0 THEN N'Bakımda' WHEN p.Id IS NULL THEN N'Boş' ELSE N'Dolu' END [State],
 p.Id PlacementId,p.StayId,s.StudentId
FROM yys.Bed b JOIN yys.Room r ON r.Id=b.RoomId JOIN yys.Block k ON k.Id=r.BlockId
LEFT JOIN yys.Placement p ON p.BedId=b.Id AND p.EndAt IS NULL
LEFT JOIN yys.Stay s ON s.Id=p.StayId;
GO
