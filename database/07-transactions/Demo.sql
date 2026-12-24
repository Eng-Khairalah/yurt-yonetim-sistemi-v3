-- SSMS'de aynı dosyayı işlem öncesinde, devirden sonra ve tahsilattan sonra çalıştırın.
-- Salt okunur. Seçili veritabanını değiştirmez.
SET NOCOUNT ON;
IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE [class] = 0 AND [name] = N'YYS.Project'
      AND CONVERT(nvarchar(128), [value]) = N'yurt-v3:67ac3c4d:' + DB_NAME()
)
    THROW 51950, N'Bu projeye ait bir gösterim veya test veritabanı seçin.', 1;

DECLARE @student int = (SELECT Id FROM yys.Student WHERE [Number] = N'1042');
IF @student IS NULL THROW 51950, N'1042 numaralı örnek öğrenci bulunamadı.', 2;

-- Boş yatak da görünür. Devirde iki yatağın durumu yer değiştirir.
SELECT v.[Label] AS [Yatak], v.[State] AS [Durum], s.[Number] AS [Öğrenci]
FROM yys.vBeds v LEFT JOIN yys.Student s ON s.Id = v.StudentId
WHERE (v.BlockCode=N'A' AND v.RoomNumber=N'101' AND v.BedCode=N'02')
   OR (v.BlockCode=N'B' AND v.RoomNumber=N'204' AND v.BedCode=N'01')
ORDER BY v.BlockCode,v.RoomNumber,v.BedCode;

-- Aynı konaklamanın ardışık yerleştirmeleri zaman sınırını paylaşır.
SELECT p.StayId AS [Konaklama], p.Id AS [Yerleştirme], v.[Label] AS [Yatak],
       p.StartAt AS [Başlangıç], p.EndAt AS [Bitiş]
FROM yys.Stay h JOIN yys.Placement p ON p.StayId = h.Id
JOIN yys.vBeds v ON v.BedId = p.BedId
WHERE h.StudentId = @student ORDER BY p.StartAt, p.Id;

-- Toplam tahsilatı ve her tahakkukun makbuz sayısını ayrı ayrı okuyun.
SELECT c.ChargeId AS [Tahakkuk], c.Amount AS [Tutar], c.Paid AS [Net ödeme],
       c.Balance AS [Kalan],
       (SELECT COUNT(*) FROM yys.Payment p WHERE p.ChargeId = c.ChargeId) AS [Makbuz]
FROM yys.vBalances c WHERE c.StudentId = @student ORDER BY c.ChargeId;

-- İlk yerleştirmenin izine devirle iki, tahsilatla bir kayıt eklenir.
SELECT a.Entity AS [Tablo], a.RecordId AS [Kayıt], a.[Action] AS [İşlem],
       a.OccurredAt AS [Zaman]
FROM yys.AuditEvent a
WHERE (a.Entity = N'Placement' AND EXISTS (
    SELECT 1 FROM yys.Placement p JOIN yys.Stay h ON h.Id = p.StayId
    WHERE p.Id = a.RecordId AND h.StudentId = @student
)) OR (a.Entity = N'Payment' AND EXISTS (
    SELECT 1 FROM yys.Payment p JOIN yys.vBalances c ON c.ChargeId = p.ChargeId
    WHERE p.Id = a.RecordId AND c.StudentId = @student
))
ORDER BY a.Id;
