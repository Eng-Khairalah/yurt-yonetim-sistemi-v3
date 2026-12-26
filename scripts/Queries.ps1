param([Parameter(Mandatory)][string]$Database)
$ErrorActionPreference='Stop'
. "$PSScriptRoot/Sql.ps1"
if($Database -notlike 'YYS_V3_Test_*'){throw 'Küçük test kümesi gerekli'}
$expected=@(
 '1042|İpek Şahin|A|101|02;1043|Çağrı Öztürk|A|101|01',
 'A|101|2|2|0|0|2;B|204|2|0|1|1|1;B|205|1|0|1|0|1',
 'A|101|2|2|2',
 '1044|Öykü Yılmaz;1045|Şule Işık',
 '1043|B|204|01|2026-09-01 10:00:00.000|2026-09-15 10:00:00.000;1043|A|101|01|2026-09-15 10:00:00.000|NULL',
 '1042|1000.00|0.00|1000.00;1043|1000.00|300.00|700.00;1044|800.00|400.00|400.00;1045|0.00|0.00|0.00',
 '1042|İpek Şahin|2026-09-05|40|1000.00;1043|Çağrı Öztürk|2026-09-05|40|700.00;1044|Öykü Yılmaz|2026-09-05|40|400.00',
 '2|350.00|300.00|400.00',
 '1042|İpek Şahin|2026-10-14 00:00:00.000|2026-10-16 00:00:00.000',
 '1042|İpek Şahin|Çıkış|2026-10-14 08:30:00.000;1043|Çağrı Öztürk|NULL|NULL',
 'P01|Elif Aydın|1;P02|Kerem Doğan|2;P03|Selin Aksoy|0',
 '1044|Öykü Yılmaz|2026-09-30 10:00:00.000|400.00'
)
foreach($i in 1..12){
 $q='Q{0:d2}' -f $i
 $sql=Get-Content "$Root/database/09-queries/$q.sql" -Raw
 $rows=@(Invoke-YysSql $Database $sql -Raw | Where-Object {$_ -and $_ -notlike 'Warning:*'} | ForEach-Object {$_.Trim().Replace('|.00','|0.00')})
 if(($rows -join ';') -cne $expected[$i-1]){throw "$q sapma. Gelen $rows. Beklenen $($expected[$i-1])"}
 Write-Output "$q geçti ($($rows.Count) satır)"
 $rows
}
