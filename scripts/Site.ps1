$Root=Split-Path $PSScriptRoot
function Initialize-YysData([string]$Database,[switch]$Small) {
    & "$PSScriptRoot/Migrate.ps1" $Database
    . "$PSScriptRoot/Sql.ps1"
    & "$PSScriptRoot/Verify.ps1" $Database -Relations
    Invoke-YysSql $Database (Get-Content "$Root/database/08-seed/01-small.sql" -Raw)
    if(!$Small){Invoke-YysSql $Database (Get-Content "$Root/database/08-seed/02-demo.sql" -Raw)}
    $env:YYS_DATABASE=$Database
    dotnet "$Root/src/api/bin/Debug/net10.0/Api.dll" --provision
    if($LASTEXITCODE){throw 'Hesap yüklenemedi'}
}
function Start-YysSite([string]$Database,[int]$Port=5273) {
    if($Database -cnotmatch '^YYS_V3_(Dev|Demo|Test_[a-zA-Z0-9_]{1,50}|Demo_[a-zA-Z0-9_]{1,50})$'){throw 'Geçersiz hedef'}
    while([Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners().Port -contains $Port){$Port++}
    $env:YYS_DATABASE=$Database
    $url="http://127.0.0.1:$Port"
    $dir=New-Item -ItemType Directory -Path "$Root/.local" -Force
    $app=Join-Path $Root 'src/api/bin/Debug/net10.0/Api.dll'
    $process=Start-Process -FilePath dotnet -WorkingDirectory "$Root/src/api" -ArgumentList @("`"$app`"",'--urls',$url) -WindowStyle Hidden -PassThru -RedirectStandardOutput "$dir/$Port.out.log" -RedirectStandardError "$dir/$Port.err.log"
    for($i=0;$i -lt 45;$i++){
        if($process.HasExited){throw "Uygulama durdu. .local/$Port.err.log dosyasını inceleyin."}
        try{
            if((Invoke-RestMethod "$url/api/ready" -TimeoutSec 6).ready){
                $info=[pscustomobject]@{Url=$url;Database=$Database;ProcessId=$process.Id;Port=$Port}
                $info | ConvertTo-Json | Set-Content "$dir/$Database.site.json"
                return $info
            }
        }catch{if($i -gt 10){break}}
        Start-Sleep -Milliseconds 500
    }
    if(!$process.HasExited){$process.Kill()}
    throw 'SQL bağlantısı doğrulanamadı.'
}
function Stop-YysSite($Site) {
    $item=Get-CimInstance Win32_Process -Filter "ProcessId=$([int]$Site.ProcessId)"
    if($item -and $item.Name -eq 'dotnet.exe' -and $item.CommandLine.Contains((Join-Path $Root 'src/api/bin/Debug/net10.0/Api.dll')) -and $item.CommandLine.Contains($Site.Url)){
        Stop-Process -Id $Site.ProcessId -ErrorAction Stop
    }
}
