#requires -Version 7.4
[CmdletBinding()]
param(
    [ValidatePattern('^YYS_V3_(Demo|(?:Demo|Test)_[A-Za-z0-9_]{1,50})$')]
    [string]$Database='YYS_V3_Demo',
    [switch]$UseInstalledWeb,
    [switch]$SamplePrograms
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
    if ($SamplePrograms) {
        Invoke-YysSql $Database (Get-Content "$Root/database/08-seed/03-programs.sql" -Raw)
    }
    Invoke-YysSql $Database (Get-Content "$Root/database/10-tests/catalog.sql" -Raw)
    Invoke-YysSql $Database 'SELECT COUNT(*) AS Ogrenci FROM yys.Student;'
    $kind=Invoke-YysSql -DatabaseName $Database -Raw -Sql @'
IF NOT EXISTS(SELECT 1 FROM dbo.SeedVersion WHERE Id=1) THROW 51998,N'Örnek veri sürümü eksik.',1;
IF EXISTS(SELECT 1 FROM dbo.SeedVersion WHERE [Profile]<>N'Legacy')
   AND (EXISTS(SELECT 1 FROM dbo.SeedVersion WHERE ProvisionedAt IS NULL)
        OR NOT EXISTS(SELECT 1 FROM yys.Account WHERE Enabled=1 AND [Role]=N'Yönetici'))
    THROW 51998,N'Hesap kurulumu eksik.',1;
SELECT [Profile] FROM dbo.SeedVersion;
'@
    if($kind.Trim() -ceq 'Legacy'){
        Write-Output 'Şema doğrulandı. Örnek veri sürümü bilinmeyen bu hedefin erişim bilgileri değiştirilmedi.'
    }else{
        Write-Output "Kurulum doğrulandı. Yerel giriş bilgileri .local/$Database.json dosyasında."
        Write-Output "./scripts/Start.ps1 -Database $Database"
    }
} finally {
    $env:YYS_DATABASE=$old
    Pop-Location
}
