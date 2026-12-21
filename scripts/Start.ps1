#requires -Version 7.4
[CmdletBinding()]
param(
    [ValidatePattern('^YYS_V3_(Demo|(?:Demo|Test)_[A-Za-z0-9_]{1,50})$')]
    [string]$Database='YYS_V3_Demo',
    [ValidateRange(1024,65534)][int]$Port=5273,
    [switch]$Stop
)
$ErrorActionPreference='Stop'
. "$PSScriptRoot/Site.ps1"
$state="$Root/.local/$Database.site.json"
$site=$null
if(Test-Path -LiteralPath $state){
    $saved=Get-Content -LiteralPath $state -Raw | ConvertFrom-Json
    if($saved.Database -ceq $Database -and $saved.Configuration -eq 'Release' -and (Test-YysSiteProcess $saved)){
        $site=$saved
    }
}
if($Stop){
    if($site){ Stop-YysSite $site; Write-Output "$Database durduruldu." }
    else { Write-Output 'Bu klasörde doğrulanmış bir sunucu çalışmıyor.' }
    return
}
foreach($file in "src/api/bin/Release/net10.0/Api.dll","src/web/dist/index.html",".local/$Database.json"){
    if(!(Test-Path -LiteralPath "$Root/$file")){throw "Önce ./scripts/Setup.ps1 -Database $Database çalıştırın."}
}
if(!$site){
    $old=$env:YYS_DATABASE
    try { $site=Start-YysSite $Database $Port -Configuration Release }
    finally { $env:YYS_DATABASE=$old }
}
if(!(Invoke-RestMethod "$($site.Url)/api/ready" -TimeoutSec 10 -NoProxy).ready -or
   (Invoke-WebRequest $site.Url -TimeoutSec 10 -NoProxy).Content -notmatch 'id="root"'){
    throw 'Web uygulaması hazır değil.'
}
$site
