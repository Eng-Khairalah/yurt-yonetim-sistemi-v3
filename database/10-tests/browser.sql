-- Playwright işlemlerini tarayıcı ve HTTP oturumundan bağımsız doğrula.
IF DB_NAME() NOT LIKE 'YYS[_]V3[_]Test[_]%' THROW 51989,N'Test hedefi gerekli.',1;
DECLARE @ipek int=(SELECT Id FROM yys.Student WHERE [Number]='1042');
DECLARE @sule int=(SELECT Id FROM yys.Student WHERE [Number]='1045');
IF NOT EXISTS(SELECT 1 FROM yys.vBeds WHERE StudentId=@ipek AND Label='B / 204 / 01')
 OR (SELECT COUNT(*) FROM yys.Placement p JOIN yys.Stay s ON s.Id=p.StayId WHERE s.StudentId=@ipek)<>2
 OR (SELECT COUNT(*) FROM yys.Payment p JOIN yys.vBalances b ON b.ChargeId=p.ChargeId WHERE b.StudentId=@ipek AND b.Balance=700 AND p.Amount=300)<>1
 THROW 51989,N'UI06 devir veya makbuz farkı.',2;
IF NOT EXISTS(SELECT 1 FROM yys.vBeds WHERE StudentId=@sule AND Label='F / 124 / 02')
 OR (SELECT COUNT(*) FROM yys.Stay WHERE StudentId=@sule)<>2
 OR NOT EXISTS(SELECT 1 FROM yys.vBalances b JOIN yys.Stay s ON s.Id=b.StayId WHERE b.StudentId=@sule AND s.EndAt IS NOT NULL AND b.Balance=25.50)
 OR (SELECT COUNT(*) FROM yys.GateEvent g JOIN yys.Stay s ON s.Id=g.StayId WHERE s.StudentId=@sule)<>2
 OR NOT EXISTS(SELECT 1 FROM yys.LeaveRequest l JOIN yys.Stay s ON s.Id=l.StayId WHERE s.StudentId=@sule AND l.[Status]=N'İptal')
 THROW 51989,N'OUT01 geçmiş veya yeniden giriş farkı.',3;
IF (SELECT COUNT(*) FROM yys.StaffDuty d JOIN yys.Staff p ON p.Id=d.StaffId WHERE p.Code='P01')<>2
 THROW 51989,N'HR01 vardiya sayısı hatalı.',4;
IF (SELECT COUNT(*) FROM yys.Student u JOIN yys.vBeds v ON v.StudentId=u.Id
    WHERE u.[Number]='95001' AND u.LastName=N'Şimşekçi' AND u.BirthDate='20040229'
      AND v.Label=N'F / 123 / 03')<>1
 THROW 51989,N'UI01 kayıt, düzenleme veya ilk yatak farkı.',5;
IF (SELECT COUNT(*) FROM yys.Student u JOIN yys.vBalances b ON b.StudentId=u.Id
    JOIN yys.Payment p ON p.ChargeId=b.ChargeId
    WHERE u.[Number]='1044' AND p.Amount=12.75 AND b.Paid=412.75 AND b.Balance=387.25)<>1
 THROW 51989,N'FIN01 kesinti sonrasında makbuz veya bakiye farkı.',6;
SELECT u.[Number],s.Id AS Konaklama,v.Label AS Yatak,s.EndAt,b.Paid,b.Balance
FROM yys.Student u JOIN yys.Stay s ON s.StudentId=u.Id
LEFT JOIN yys.vBeds v ON v.StayId=s.Id LEFT JOIN yys.vBalances b ON b.StayId=s.Id
WHERE u.[Number] IN ('1042','1044','1045','95001') ORDER BY u.[Number],s.StartAt;
