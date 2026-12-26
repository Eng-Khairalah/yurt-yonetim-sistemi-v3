#requires -Version 7.4
# Yalnız ilk kurulum. Var olan sunum için Start.ps1 kullanın.
[CmdletBinding()]
param(
    [ValidatePattern('^YYS_V3_Demo_Academic[A-Za-z0-9_]{1,40}$')]
    [string]$Database='YYS_V3_Demo_Academic300'
)
$ErrorActionPreference='Stop'
$PSNativeCommandUseErrorActionPreference=$true
. "$PSScriptRoot/Sql.ps1"
if ($Database -cnotmatch '^YYS_V3_Demo_Academic[A-Za-z0-9_]{1,40}$') {throw 'Geçersiz hedef.'}
if (Test-Path -LiteralPath "$Root/.local/$Database.json") {throw 'Yerel hesap dosyası var. Start.ps1 kullanın veya yeni bir hedef seçin.'}
$exists=Invoke-YysSql -Bootstrap -Raw $Database "SET NOCOUNT ON; SELECT IIF(DB_ID(N'$Database') IS NULL,0,1);"
if ("$exists".Trim() -ne '0') {throw 'Bu ad kullanımda. Yeni bir ad seçin veya Start.ps1 kullanın.'}
& "$PSScriptRoot/Setup.ps1" -Database $Database -SamplePrograms
Invoke-YysSql $Database (Get-Content -LiteralPath "$Root/database/08-seed/04-academic.sql" -Raw)
& "$PSScriptRoot/Verify.ps1" -Database $Database -Relations
Write-Output "Sunum hazır. ./scripts/Start.ps1 -Database $Database -Port 5510"
