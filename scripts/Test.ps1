#requires -Version 7.4
[CmdletBinding()]
param(
    [switch]$Screenshots,
    [ValidateSet('all','historical','sql','reports','api','browser','regression')]
    [string]$Stage='all'
)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
. "$PSScriptRoot/Site.ps1"
. "$PSScriptRoot/Sql.ps1"
. "$PSScriptRoot/Contracts.ps1"
$previous = @{}
foreach ($name in 'YYS_TEST_URL','YYS_TEST_DB','YYS_TEST_CREDENTIALS','YYS_EVIDENCE','YYS_DATABASE') { $previous[$name]=[Environment]::GetEnvironmentVariable($name) }
$run = [guid]::NewGuid().ToString('N').Substring(0,12)
$prefix = "YYS_V3_Test_$run"
$evidence = (New-Item -ItemType Directory -Path "$Root/.local/run-$run").FullName
function Invoke-YysScenario([string]$Target,[string]$File) {
    if (!$Target.StartsWith($prefix)) { throw 'Yalıtım hatası' }
    Invoke-YysSql $Target (Get-Content -LiteralPath "$Root/database/$File.sql" -Raw)
}
function Invoke-YysSuite([string]$Target,[string]$Kind) {
    if (!$Target.StartsWith($prefix)) { throw 'Yalıtım hatası' }
    Initialize-YysData $Target -Small:($Kind -eq 'reports')
    if ($Kind -eq 'regression') {
        Invoke-YysScenario $Target '10-tests/account-bindings'
        Invoke-YysScenario $Target '10-tests/session-authority'
        Invoke-YysScenario $Target '10-tests/staff-schedule'
        Invoke-YysScenario $Target '10-tests/review-queue'
    }
    if ($Kind -eq 'reports') { & "$Root/scripts/Queries.ps1" $Target }
    if ($Kind -eq 'browser') { & "$Root/scripts/Measure.ps1" -Database $Target }
    $site = Start-YysSite $Target 5380
    $env:YYS_TEST_URL = $site.Url
    $env:YYS_TEST_CREDENTIALS = "$Root/.local/$Target.json"
    $env:YYS_TEST_DB = $Target
    $env:YYS_EVIDENCE = if ($Screenshots) {"$evidence/ui"} else {''}
    try {
        Assert-YysOpenApi (Invoke-RestMethod "$($site.Url)/openapi/v1.json")
        if ($Kind -eq 'api') {
            dotnet test "$Root/tests/ApiTests" --no-build --logger 'console;verbosity=detailed'
        } else {
            Push-Location "$Root/src/web"
            try {
                [string[]]$specs = @(Get-YysSpecFilters $plan[$Kind])
                node node_modules/@playwright/test/cli.js test --forbid-only @specs --output "$evidence/$Kind"
            } finally { Pop-Location }
        }
        if ($LASTEXITCODE) { throw "$Kind başarısız" }
    } finally { Stop-YysSite $site }
    if ($Kind -eq 'regression') { Invoke-YysScenario $Target '10-tests/move-rollback' }
    if ($Kind -eq 'browser') {
        Invoke-YysScenario $Target '10-tests/browser'
        Invoke-YysScenario $Target '10-tests/payment-browser'
    }
}
Push-Location $Root
try {
    & {
        Write-Output "Koşum $run"
        if (!(Test-Path "$Root/src/web/node_modules")) { throw 'Önce scripts/Setup.ps1 çalıştırın.' }
        if ($Stage -ne 'all') {
            Write-Output "Hedefli sınama ($Stage). Önceden derlenmiş çıktılar kullanılır."
            if ($Stage -in 'reports','api','browser','regression') {
                $plan=Get-YysSpecPlan
                Invoke-YysSuite "${prefix}_$Stage" $Stage
                return
            }
            if ($Stage -eq 'historical') {
                & "$Root/scripts/CheckHistoricalUpgrade.ps1"
                return
            }
        }
        if ($Stage -eq 'all') {
            & "$PSScriptRoot/CheckContracts.ps1"
            $plan=Get-YysSpecPlan
            Push-Location "$Root/src/web"
            try { Assert-YysCollection $plan } finally { Pop-Location }
            dotnet restore tests/ApiTests --locked-mode
            dotnet build tests/ApiTests --no-restore
            Push-Location "$Root/src/web"
            try {
                npm run lint
                npm run build
                npm test
            } finally { Pop-Location }
        }
        $database = "${prefix}_Sql"
        & "$Root/scripts/Migrate.ps1" $database
        if ($Stage -eq 'all') {
            $again = & "$Root/scripts/Migrate.ps1" $database
            if ($again -match 'Uygulandı') { throw 'Tekrarlı geçiş' }
            & "$Root/scripts/CheckMigration.ps1" $database
            & "$Root/scripts/CheckCatalog.ps1"
            & "$Root/scripts/CheckSeed.ps1" -OnlyData
            & "$Root/scripts/CheckHistoricalUpgrade.ps1"
        }
        & "$Root/scripts/Verify.ps1" $database -Relations
        foreach ($file in '10-tests/catalog','10-tests/M06','10-tests/labels','10-tests/edit-versions','10-tests/skip-identical','10-tests/historical-queries','10-tests/DB01','10-tests/procedures','10-tests/DB02','10-tests/M15','10-tests/TR01','07-transactions/TX01','10-tests/H03') {
            Write-Output $file
            Invoke-YysScenario $database $file
        }
        Invoke-YysScenario $database '10-tests/admission-rollback'
        Invoke-YysScenario $database '10-tests/initial-rollback'
        & "$Root/scripts/Races.ps1" -Database $database
        & "$Root/scripts/Offline.ps1"
        if ($Stage -eq 'sql') { return }
        Invoke-YysSuite "${prefix}_Reports" 'reports'
        Invoke-YysSuite "${prefix}_Api" 'api'
        Invoke-YysSuite "${prefix}_Browser" 'browser'
        Invoke-YysSuite "${prefix}_Regression" 'regression'
        Write-Output "Kontroller tamamlandı. Kayıt $evidence"
    } | Tee-Object -FilePath "$evidence/test.txt"
} finally {
    Pop-Location
    foreach ($name in $previous.Keys) { [Environment]::SetEnvironmentVariable($name,$previous[$name],'Process') }
}
