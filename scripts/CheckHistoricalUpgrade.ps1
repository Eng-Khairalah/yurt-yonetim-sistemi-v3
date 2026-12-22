#requires -Version 7.4
# M05 • Yeni bir proje sınamasına eski sürüm ve iki ödeme geçmişi kur.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
. "$PSScriptRoot/Sql.ps1"
$run=[guid]::NewGuid().ToString('N')
$db="YYS_V3_Test_M05_$run"
$trial=Join-Path "$Root/.local" "Tarih sınaması $run"
New-Item -Path "$trial/scripts","$trial/database" -ItemType Directory | Out-Null
foreach($file in 'Migrate.ps1','MigrationPlan.ps1','Sql.ps1'){
    Copy-Item -LiteralPath "$PSScriptRoot/$file" -Destination "$trial/scripts"
}
Get-ChildItem -LiteralPath "$Root/database" -Directory | Where-Object Name -Match '^0[0-6]-' |
    Copy-Item -Destination "$trial/database" -Recurse
$original=Get-Content -LiteralPath "$Root/database/migrations.txt" -TotalCount 26
[IO.File]::WriteAllText("$trial/database/migrations.txt",($original -join "`n")+"`n")
& "$trial/scripts/Migrate.ps1" $db | Out-Null
Invoke-YysSql $db @'
IF DB_NAME() NOT LIKE N'YYS[_]V3[_]Test[_]M05[_]%' OR (SELECT COUNT(*) FROM dbo.SchemaMigration)<>26
    THROW 51968,N'Yeni M05 hedefi ve özgün geçişler gerekli.',11;
DECLARE @day datetime2(3)=CONVERT(date,yys.LocalNow());
DECLARE @period date=DATEADD(day,1,EOMONTH(@day,-2));
INSERT yys.Student([Number],FirstName,LastName,BirthDate) VALUES(N'991005',N'Geçmiş',N'Örnek','20020202');
DECLARE @student int=SCOPE_IDENTITY();
INSERT yys.Stay(StudentId,StartAt) VALUES(@student,@period);
DECLARE @stay int=SCOPE_IDENTITY();
INSERT yys.FeeType([Name]) VALUES(N'Düzenleme izi'),(N'Çelişkili örnek');
INSERT yys.Charge(StayId,FeeTypeId,[Period],DueDate,Amount)
SELECT @stay,Id,@period,@period,1000 FROM yys.FeeType;
-- Aktarılan geçmişte makbuzun örnek tarihi yükleme izinden önce olabilir.
INSERT yys.Payment(ChargeId,Amount,RequestKey,PaidAt)
SELECT c.Id,300,NEWID(),DATEADD(day,-1,@day)
FROM yys.Charge c JOIN yys.FeeType f ON f.Id=c.FeeTypeId WHERE f.Name=N'Çelişkili örnek';
INSERT yys.LeaveRequest(StayId,StartAt,EndAt,Reason)
VALUES(@stay,@period,DATEADD(day,1,@day),N'Geçiş öncesi');
UPDATE yys.LeaveRequest SET [Status]=N'Bekliyor' WHERE StayId=@stay;
UPDATE yys.LeaveRequest SET [Status]=N'Onaylandı' WHERE StayId=@stay;
'@
$ledger='SELECT Id,AccountId,Entity,RecordId,[Action],CONVERT(varchar(23),OccurredAt,121) FROM yys.AuditEvent ORDER BY Id'
$before=@(Invoke-YysSql $db $ledger -Raw)
& "$PSScriptRoot/Migrate.ps1" $db | Out-Null
$after=@(Invoke-YysSql $db $ledger -Raw)
if(Compare-Object $before $after -CaseSensitive){throw 'Geçiş denetim izlerini değiştirdi.'}
Invoke-YysSql $db @'
IF NOT EXISTS(
    SELECT 1 FROM yys.Charge c JOIN yys.FeeType f ON f.Id=c.FeeTypeId
    JOIN yys.AuditEvent e ON e.Entity=N'Charge' AND e.RecordId=c.Id AND e.[Action]=N'INSERT'
    WHERE f.Name=N'Düzenleme izi' AND c.IssuedAt=e.OccurredAt
) OR NOT EXISTS(
    SELECT 1 FROM yys.Charge c JOIN yys.FeeType f ON f.Id=c.FeeTypeId
    WHERE f.Name=N'Çelişkili örnek' AND c.IssuedAt IS NULL
) THROW 51968,N'Eski tahakkukun kanıt durumu hatalı.',12;
DECLARE @limit datetime2(3)=DATEADD(day,1,CONVERT(date,yys.LocalNow()));
IF (SELECT COUNT(*) FROM yys.ChargeBalancesBefore(@limit))<>1
 OR (SELECT SUM(Balance) FROM yys.vBalances)<>1700
    THROW 51968,N'Tarihsiz kayıt güncel ve tarihli hesaplarda yanlış işlendi.',13;
DECLARE @observed datetime2(3)=(
    SELECT ChangedAt FROM yys.LeaveStatusHistory WHERE Origin=N'Gözlem' AND AccountId IS NULL
);
IF @observed IS NULL OR (SELECT COUNT(*) FROM yys.LeaveStatusHistory)<>1
 OR EXISTS(SELECT 1 FROM yys.LeaveDecisionsAt(DATEADD(millisecond,-1,@observed)))
 OR NOT EXISTS(SELECT 1 FROM yys.LeaveDecisionsAt(@observed) WHERE [Status]=N'Onaylandı')
    THROW 51968,N'İlk gözlemden önce eski izin kararı varsayıldı.',14;
'@
Write-Output "M05 $db. Kanıtlı tarih, belirsiz tarih, eski izin ve $($before.Count) özgün iz doğrulandı."
