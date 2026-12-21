#requires -Version 7.4
[CmdletBinding()]
param(
    [ValidatePattern('^YYS_V3_(Demo|(?:Demo|Test)_[A-Za-z0-9_]{1,50})$')]
    [string]$Database='YYS_V3_Demo',
    [switch]$UseInstalledWeb
)
$ErrorActionPreference='Stop'
$PSNativeCommandUseErrorActionPreference=$true
. "$PSScriptRoot/Site.ps1"
. "$PSScriptRoot/Sql.ps1"
$old=$env:YYS_DATABASE
Push-Location $Root
try {
    foreach($command in 'dotnet','node','npm'){Get-Command $command -ErrorAction Stop | Out-Null}
    if(!(Test-Path -LiteralPath $SqlCmd)){throw 'ODBC sqlcmd bulunamadı.'}
    if(!((dotnet --list-sdks) -match '^10\.')){throw '.NET 10 SDK kurulmalı.'}
    dotnet restore tests/ApiTests --locked-mode
    dotnet build src/api -c Release --no-restore
    Push-Location "$Root/src/web"
    try {
        if($UseInstalledWeb){ npm ls --depth=0 } else { npm ci --ignore-scripts --no-fund --no-audit --prefer-offline }
        npm run build
    } finally { Pop-Location }
    Initialize-YysData $Database -Configuration Release
    Invoke-YysSql $Database (Get-Content "$Root/database/10-tests/catalog.sql" -Raw)
    Invoke-YysSql $Database "IF (SELECT COUNT(*) FROM yys.Account)<>3 THROW 51998,N'Hesaplar eksik.',1; SELECT COUNT(*) AS Ogrenci FROM yys.Student;"
    Write-Output "Kurulum doğrulandı. Yerel giriş bilgileri .local/$Database.json dosyasında."
    Write-Output "./scripts/Start.ps1 -Database $Database"
} finally {
    $env:YYS_DATABASE=$old
    Pop-Location
}
