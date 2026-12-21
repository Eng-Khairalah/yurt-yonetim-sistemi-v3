#requires -Version 7.4
param([Parameter(Mandatory)][string]$Database)
$ErrorActionPreference='Stop'
$PSNativeCommandUseErrorActionPreference=$false
if ($Database -cnotmatch '^YYS_V3_Test_[A-Za-z0-9_]{1,50}$') {throw 'Yalıtılmış hedef zorunlu.'}
. "$PSScriptRoot/Sql.ps1"
$read = 'SELECT Seq,FileName,Checksum FROM dbo.SchemaMigration ORDER BY Seq'
$before = @(Invoke-YysSql $Database $read -Raw)
if ($before.Count -lt 26){throw 'Tam şema gerekli.'}
$trial = Join-Path "$Root/.local" ("Geçiş sınaması "+[guid]::NewGuid().ToString('N'))
New-Item -Path "$trial/scripts" -ItemType Directory | Out-Null
Copy-Item "$Root/scripts/Migrate.ps1","$Root/scripts/Sql.ps1" -Destination "$trial/scripts"
Copy-Item -LiteralPath "$Root/database" -Destination "$trial/database" -Recurse
# Yayınlanan dosya korunur. Yalnız deney kopyasının sonuna yorum eklenir.
Add-Content -LiteralPath "$trial/database/01-tables/01-Block.sql" -Value '-- Özet denemesi'
$lines = & (Get-Process -Id $PID).Path -NoProfile -File "$trial/scripts/Migrate.ps1" -Database $Database 2>&1
if (!$LASTEXITCODE -or !($lines -match '51000') -or !($lines -match 'Geçiş sırası')) {throw 'Özet farkı denetlenmedi.'}
$after = @(Invoke-YysSql $Database $read -Raw)
if (Compare-Object $before $after) {throw 'Geçmiş değişti.'}
Write-Output "Şema sapması 51000 ile reddedildi. $($after.Count) geçiş değişmeden kaldı."
