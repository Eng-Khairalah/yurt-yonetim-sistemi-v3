#requires -Version 7.4
param([Parameter(Mandatory)][string]$Database)
$ErrorActionPreference='Stop'
. "$PSScriptRoot/Catalog.ps1"
$expected=@(Get-Content -LiteralPath "$Root/database/catalog.txt" -Encoding utf8)
$actual=@(Get-YysCatalog $Database)
Assert-YysCatalog $expected $actual
Assert-YysAppIsolation $Database
Write-Output "M09 geçiş günlüğü, $($actual.Count) katalog satırı ve YysApp sınırları doğrulandı."
