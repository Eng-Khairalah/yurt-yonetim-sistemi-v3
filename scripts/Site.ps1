$Root=Split-Path $PSScriptRoot
function Initialize-YysData([string]$Database,[switch]$Small,[ValidateSet('Debug','Release')]$Configuration='Debug') {
    & "$PSScriptRoot/Migrate.ps1" $Database
    . "$PSScriptRoot/Sql.ps1"
    & "$PSScriptRoot/Verify.ps1" $Database -Relations
    . "$PSScriptRoot/Seed.ps1"
    $kind=Invoke-YysSeed $Database -Small:$Small
    if($kind -ceq 'Legacy'){
        Write-Warning 'Örnek veri geçmişi bilinmiyor. Mevcut veriler korundu, hesap oluşturulmadı.'
        return
    }
    $env:YYS_DATABASE=$Database
    dotnet "$Root/src/api/bin/$Configuration/net10.0/Api.dll" --provision
    if($LASTEXITCODE){throw 'Hesap yüklenemedi'}
}
function Start-YysSite([string]$Database,[int]$Port=5273,[ValidateSet('Debug','Release')]$Configuration='Debug') {
    if($Database -cnotmatch '^YYS_V3_(Dev|Demo|Test_[a-zA-Z0-9_]{1,50}|Demo_[a-zA-Z0-9_]{1,50})$'){throw 'Geçersiz hedef'}
    while([Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners().Port -contains $Port){$Port++}
    $env:YYS_DATABASE=$Database
    $url="http://127.0.0.1:$Port"
    $dir=New-Item -ItemType Directory -Path "$Root/.local" -Force
    $app=Join-Path $Root "src/api/bin/$Configuration/net10.0/Api.dll"
    $process=Start-Process -FilePath dotnet -WorkingDirectory "$Root/src/api" -ArgumentList @("`"$app`"",'--urls',$url) -WindowStyle Hidden -PassThru -RedirectStandardOutput "$dir/$Port.out.log" -RedirectStandardError "$dir/$Port.err.log"
    for($i=0;$i -lt 45;$i++){
        if($process.HasExited){throw "Uygulama durdu. .local/$Port.err.log dosyasını inceleyin."}
        try{
            if((Invoke-RestMethod "$url/api/ready" -TimeoutSec 6).ready){
                $info=[pscustomobject]@{Url=$url;Database=$Database;ProcessId=$process.Id;Port=$Port;Configuration=$Configuration}
                $info | ConvertTo-Json | Set-Content "$dir/$Database.site.json"
                return $info
            }
        }catch{if($i -gt 10){break}}
        Start-Sleep -Milliseconds 500
    }
    if(!$process.HasExited){$process.Kill()}
    throw 'SQL bağlantısı doğrulanamadı.'
}
function Test-YysSiteProcess($Site) {
    $configuration=$Site.Configuration ?? 'Debug'
    if($configuration -notin 'Debug','Release' -or $Site.Url -cne "http://127.0.0.1:$([int]$Site.Port)"){return $false}
    $item=Get-CimInstance Win32_Process -Filter "ProcessId=$([int]$Site.ProcessId)"
    $app=Join-Path $Root "src/api/bin/$configuration/net10.0/Api.dll"
    return $item -and $item.Name -eq 'dotnet.exe' -and $item.CommandLine.Contains($app,[StringComparison]::OrdinalIgnoreCase) -and $item.CommandLine.EndsWith("--urls $($Site.Url)")
}
function Stop-YysSite($Site) {
    if(Test-YysSiteProcess $Site){
        Stop-Process -Id ([int]$Site.ProcessId) -ErrorAction Stop
    }
}
