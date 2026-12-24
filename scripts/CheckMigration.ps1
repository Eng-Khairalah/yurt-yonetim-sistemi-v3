#requires -Version 7.4
# Test.ps1 temiz kurulumunu verir. Tek başına çalıştırılırsa iki yeni test hedefi açılır.
param([string]$Database)
$ErrorActionPreference='Stop'
$PSNativeCommandUseErrorActionPreference=$false
. "$PSScriptRoot/Sql.ps1"
$run=[guid]::NewGuid().ToString('N')
if(!$Database){
    $Database="YYS_V3_Test_M07_${run}_Fresh"
    & "$PSScriptRoot/Migrate.ps1" $Database | Out-Null
}
if($Database -cnotmatch '^YYS_V3_Test_[A-Za-z0-9_]{1,50}$'){throw 'Yalıtılmış hedef zorunlu.'}
$plan=@(& "$PSScriptRoot/MigrationPlan.ps1")
$read='SELECT Seq,FileName,Checksum,CONVERT(varchar(23),AppliedAt,121) FROM dbo.SchemaMigration ORDER BY Seq'
function Test-YysLedger([string]$Target,$Expected){
    $actual=@(Invoke-YysSql $Target $read -Raw)
    if($actual.Count -ne $Expected.Count){throw 'Geçiş sayısı planla uyuşmuyor.'}
    foreach($row in $Expected){
        if(!$actual[$row.Seq-1].StartsWith("$($row.Seq)|$($row.Name)|$($row.Checksum)|",[StringComparison]::Ordinal)){
            throw "Geçiş geçmişi hatalı. Sıra $($row.Seq)."
        }
    }
    $actual
}
$clean=@(Test-YysLedger $Database $plan)
$again=& "$PSScriptRoot/Migrate.ps1" $Database
if($again -match 'Uygulandı' -or (Compare-Object $clean @(Test-YysLedger $Database $plan) -CaseSensitive)){throw 'Tekrarlı geçiş.'}
Write-Output "M07 temiz kurulum ve ikinci koşum geçti. $($plan.Count) geçiş."

# Yayımlanmış 26 geçişle ayrı bir veritabanı kur ve içine örnek kayıt koy.
$upgrade="YYS_V3_Test_M07_${run}_Upgrade"
$trial=Join-Path "$Root/.local" "Geçiş sınaması $run"
$manifest="$trial/database/migrations.txt"
$upgrades="$trial/database/11-upgrades"
New-Item -Path "$trial/scripts",$upgrades -ItemType Directory | Out-Null
foreach($name in 'Migrate.ps1','MigrationPlan.ps1','Sql.ps1'){
    Copy-Item -LiteralPath "$PSScriptRoot/$name" -Destination "$trial/scripts"
}
Get-ChildItem -LiteralPath "$Root/database" -Directory | Where-Object Name -Match '^0[0-6]-' |
    Copy-Item -Destination "$trial/database" -Recurse
$lines=Get-Content -LiteralPath "$Root/database/migrations.txt"
[IO.File]::WriteAllText($manifest,($lines[0..25] -join "`n")+"`n")
& "$trial/scripts/Migrate.ps1" $upgrade | Out-Null
$baseline=@(Test-YysLedger $upgrade $plan[0..25])
Invoke-YysSql $upgrade "INSERT yys.Student([Number],FirstName,LastName,BirthDate) VALUES(N'991001',N'Örnek',N'Öğrenci','20050203');"
$student='SELECT Id,[Number],FirstName,LastName,CONVERT(char(8),BirthDate,112),CONVERT(varchar(18),[Version],1) FROM yys.Student WHERE [Number]=N''991001'''
$original=@(Invoke-YysSql $upgrade $student -Raw)
if($original.Count -ne 1){throw 'Örnek kayıt eklenemedi.'}

# Gerçek ileri geçişlerden sonra yalnız geçici kopyaya bir gözlem geçişi ekle.
if($plan.Count -gt 26){
    Get-ChildItem -LiteralPath "$Root/database/11-upgrades" -File -Filter '*.sql' | Copy-Item -Destination $upgrades
}
Copy-Item -LiteralPath "$Root/database/migrations.txt" -Destination $manifest
$next=($plan.Count+1).ToString('D4')
$file="$next-deneme.sql"
$probe="IF NOT EXISTS (SELECT 1 FROM yys.Student WHERE [Number]=N'991001') THROW 51990,N'Öğrenci korunmadı.',1;"
[IO.File]::WriteAllText("$upgrades/$file",$probe)
& "$trial/scripts/MigrationPlan.ps1" -Register $file | Out-Null
$extended=@(& "$trial/scripts/MigrationPlan.ps1")
& "$trial/scripts/Migrate.ps1" $upgrade | Out-Null
$before=@(Test-YysLedger $upgrade $extended)
if(Compare-Object $before[0..25] $baseline -CaseSensitive){throw 'Geçmiş değişti.'}
if(Compare-Object $original @(Invoke-YysSql $upgrade $student -Raw) -CaseSensitive){throw 'Öğrenci kaydı değişti.'}
Invoke-YysSql $upgrade "IF NOT EXISTS(SELECT 1 FROM dbo.SeedVersion WHERE [Profile]=N'Legacy' AND [Version]=0 AND ProvisionedAt IS NULL) THROW 51934,N'Dolu hedefin örnek veri sürümü doğru kaydedilmedi.',1;"
Write-Output "M07 dolu hedef yükseltildi. 26 özgün sıra, yol, özet, uygulama zamanı ve öğrenci korundu."

function Test-YysRefusal([string]$Message){
    $result=& (Get-Process -Id $PID).Path -NoProfile -File "$trial/scripts/Migrate.ps1" -Database $upgrade 2>&1
    if(!$LASTEXITCODE -or ($result -join ' ') -notmatch $Message){throw "Beklenen ret alınamadı. $Message"}
    if(Compare-Object $before @(Test-YysLedger $upgrade $extended) -CaseSensitive){throw 'Ret sonrası geçmiş değişti.'}
    Write-Output "M07 beklenen ret doğrulandı. $Message"
}

# Sadece kopyada değişiklik yap. Yayımlanmış dosyayı ve yeni geçişi ayrı ayrı sına.
Add-Content -LiteralPath "$trial/database/01-tables/01-Block.sql" -Value '-- Özet farkı'
Test-YysRefusal 'Geçiş özeti değişti'
Copy-Item -LiteralPath "$Root/database/01-tables/01-Block.sql" -Destination "$trial/database/01-tables"
Add-Content -LiteralPath "$upgrades/$file" -Value ' -- Özet farkı'
Test-YysRefusal 'Geçiş özeti değişti'
# Birlikte değiştirilen dosya ve plana karşı SQL günlüğü son denetim katmanıdır.
$changed=(Get-FileHash -LiteralPath "$upgrades/$file").Hash
$text=[IO.File]::ReadAllText($manifest).Replace($extended[-1].Checksum,$changed)
[IO.File]::WriteAllText($manifest,$text)
Test-YysRefusal '51000.*Geçiş sırası'
[IO.File]::WriteAllText("$trial/database/01-tables/00-deneme.sql",$probe)
Test-YysRefusal 'Plan dışı geçiş'
[IO.File]::WriteAllText($manifest,$text.Replace("$next 11-upgrades/","$(([int]$next+1).ToString('D4')) 11-upgrades/"))
Test-YysRefusal 'Geçiş sırasında boşluk'
