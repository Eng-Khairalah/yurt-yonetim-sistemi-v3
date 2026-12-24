-- M06 • Takvim gününü SQL Server'ın İstanbul saatinde tek kez sabitle.
CREATE OR ALTER PROCEDURE yys.usp_Report @AsOf date=NULL, @BlockId int=NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @today date=CONVERT(date,yys.LocalNow());
    SET @AsOf=COALESCE(@AsOf,@today);
    IF @AsOf>@today
        THROW 51026,N'İstanbul saatine göre bugün veya daha eski bir gün seçin.',1;

    -- Tam gece yarısında başlayan atama yeni güne aittir.
    -- Tam bu sınırda biten atama önceki günün son anında hâlâ geçerlidir.
    DECLARE @nextDay datetime2(3)=DATEADD(day,1,@AsOf);
    SELECT b.Code AS Bina,r.[Number] AS Oda,COUNT(p.Id) AS KalanOgrenci
    FROM yys.Block b
    JOIN yys.Room r ON r.BlockId=b.Id
    LEFT JOIN yys.Bed d ON d.RoomId=r.Id
    LEFT JOIN yys.Placement p ON p.BedId=d.Id
        AND p.StartAt<@nextDay AND (p.EndAt IS NULL OR p.EndAt>=@nextDay)
    WHERE @BlockId IS NULL OR b.Id=@BlockId
    GROUP BY b.Code,r.[Number]
    ORDER BY b.Code,r.[Number];
END;
GO
