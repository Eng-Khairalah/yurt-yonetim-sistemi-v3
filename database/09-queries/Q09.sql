-- Q09 • Belirli bir anda kimlerin onaylı izni ve geçerli konaklaması vardı?
-- @At İstanbul yerel saatidir. Hem izin hem konaklama için başlangıç dahil, bitiş hariçtir.
-- LeaveDecisionsAt, her izin için @At anındaki veya önceki son kararı getirir.
-- Aynı milisaniyedeki kararlar olay kimliğiyle sıralanır. Sonraki iptal geçmişi değiştirmez.
-- Güvenilir ilk gözlemden önceki durum bilinmiyorsa kayıt dışarıda kalır.
-- Stay ve Student ile birleştirilen satırlar numara, ad ve izin aralığı verir.
-- Yeni küçük örnekte 15 Ekim 2026 öğlen yalnız 1042 numaralı İpek Şahin izinlidir.
DECLARE @At datetime2(3)='2026-10-15T12:00:00';

SELECT s.[Number] AS Numara, CONCAT(s.FirstName,N' ',s.LastName) AS AdSoyad,
       l.StartAt AS Baslangic, l.EndAt AS Bitis
FROM yys.LeaveDecisionsAt(@At) l
INNER JOIN yys.Stay h ON h.Id=l.StayId
INNER JOIN yys.Student s ON s.Id=h.StudentId
WHERE l.[Status]=N'Onaylandı' AND l.StartAt<=@At AND @At<l.EndAt
  AND h.StartAt<=@At AND (h.EndAt IS NULL OR @At<h.EndAt)
ORDER BY s.[Number], l.LeaveRequestId;
