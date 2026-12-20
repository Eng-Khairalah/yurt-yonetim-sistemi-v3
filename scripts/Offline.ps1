#requires -Version 7.4
# API01: SQL hizmetini durdurmadan, yalnızca bu alt sürece mevcut olmayan bir hedef ver.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/Sql.ps1"
$app = Join-Path $Root 'src/api/bin/Debug/net10.0/Api.dll'
if (!(Test-Path -LiteralPath $app -PathType Leaf)) { throw 'Önce API projesini Debug yapılandırmasında derleyin.' }
$missing = 'YYS_V3_Test_' + [guid]::NewGuid().ToString('N')
$verify = @"
SET NOCOUNT ON;
IF CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) COLLATE Latin1_General_100_CI_AS<>N'$env:COMPUTERNAME\SQLEXPRESS'
  OR DB_ID(N'$missing') IS NOT NULL THROW 51942,N'Çevrimdışı test hedefi uygun değil.',1;
"@
& $SqlCmd -S '.\SQLEXPRESS' -E -C -d master -b -I -x -l 8 -Q $verify
if ($LASTEXITCODE) { throw 'API01 için boş hedef doğrulanamadı.' }
$listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,0)
try {
    $listener.Start()
    $url = 'http://127.0.0.1:' + $listener.LocalEndpoint.Port
} finally {
    $listener.Stop()
}
$server = $null
try {
    $server = Start-Process -FilePath dotnet -WorkingDirectory "$Root/src/api" -WindowStyle Hidden -PassThru `
        -ArgumentList @("`"$app`"", '--urls', $url) -Environment @{YYS_DATABASE=$missing}
    $response = $null
    for ($i=0; $i -lt 50; $i++) {
        if ($server.HasExited) { throw 'API01 deneme sunucusu erken kapandı.' }
        try {
            $response = Invoke-WebRequest "$url/api/ready" -SkipHttpErrorCheck -NoProxy -TimeoutSec 10
            break
        } catch [System.Net.Http.HttpRequestException] {
            Start-Sleep -Milliseconds 300
        }
    }
    if (!$response -or $server.HasExited) { throw 'API01 deneme sunucusundan yanıt alınamadı.' }
    if ($response.StatusCode -ne 503) { throw "API01 HTTP 503 bekleniyordu, alınan $($response.StatusCode)." }
    $json = if ($response.Content -is [byte[]]) {[Text.Encoding]::UTF8.GetString($response.Content)} else {[string]$response.Content}
    $problem = $json | ConvertFrom-Json
    if ($problem.status -ne 503 -or $problem.code -ne 'database' -or !$problem.title -or !$problem.traceId -or
        $json -match 'SQLEXPRESS|SqlException|YYS_V3_|Data Source=|StackTrace') {
        Write-Output ($problem.psobject.Properties.Name -join ',')
        throw 'API01 veritabanı erişim hatası güvenli biçimde bildirilmedi.'
    }
    Write-Output "API01 GET /api/ready → HTTP 503, kod=$($problem.code), mesaj=$($problem.title) Tanı kimliği mevcut."
} finally {
    if ($server) {
        if (!$server.HasExited) {
            $server.Kill()
            if (!$server.WaitForExit(10000)) { throw 'Deneme sunucusu sonlandırılamadı.' }
        }
        $server.Dispose()
    }
}
