#requires -Version 7.4
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Database,
    [Parameter(Mandatory)][ValidateSet('Before','After')][string]$Stage,
    [ValidatePattern('^[a-zA-Z0-9_-]{1,32}$')][string]$Pair='m10',
    [ValidateRange(5,15)][int]$Rounds=7,
    [ValidatePattern('^[.#][a-zA-Z][a-zA-Z0-9_-]{0,63}$')][string]$ReadySelector='.metrics'
)
$ErrorActionPreference='Stop'
$PSNativeCommandUseErrorActionPreference=$true
$step='Başlangıç'
$completed=$false
try {
    if ($Database -cnotmatch '^YYS_V3_Test_[a-zA-Z0-9_]{1,50}$') { throw 'Hedef' }
    $scripts=if ((Split-Path -Leaf $PSScriptRoot) -eq 'scripts') {
        $PSScriptRoot
    } else {
        [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../scripts'))
    }
    . "$scripts/Site.ps1"
    . "$scripts/Sql.ps1"
    $local=Join-Path $Root '.local'
    $beforeFile=Join-Path $local "startup-$Pair-before.json"
    $outFile=Join-Path $local "startup-$Pair-$($Stage.ToLowerInvariant()).json"
    function Assert-StartupFile([string]$Path) {
        $item=Get-Item -LiteralPath $Path -Force
        if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
            $item.DirectoryName -ine $local) { throw 'Dosya' }
    }

    $step='Yerel ölçüm dosyaları ve tekil çalışma adı'
    if ((Get-Item -LiteralPath $local -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Dizin' }
    if (Test-Path -LiteralPath $outFile) { throw 'Var olan ölçüm' }
    $state=Join-Path $local "$Database.site.json"
    Assert-StartupFile $state
    Assert-StartupFile (Join-Path $local "$Database.json")
    $site=Get-Content -Raw -LiteralPath $state | ConvertFrom-Json
    function Assert-StartupSite {
        if ($site.Database -cne $Database -or $site.Configuration -cnotin 'Release','Debug' -or
            $site.Port -lt 1024 -or $site.Port -gt 65535 -or !(Test-YysSiteProcess $site)) { throw 'Sunucu' }
        $owner=Get-NetTCPConnection -State Listen -LocalAddress '127.0.0.1' -LocalPort $site.Port
        if ($owner.OwningProcess -ne $site.ProcessId) { throw 'Süreç' }
    }
    $step='Yerel test sunucusu ve işlem sahipliği'
    Assert-StartupSite
    if (!(Invoke-RestMethod "$($site.Url)/api/ready" -NoProxy -TimeoutSec 10 -MaximumRedirection 0).ready) {
        throw 'Sunucu hazır değil'
    }

    $fixtureSql=Get-Content -Raw -LiteralPath "$PSScriptRoot/StartupFixture.sql"
    function Get-StartupFixture {
        $value=((Invoke-YysSql $Database $fixtureSql -Raw 2>&1) -join '').Trim()
        if ($value -cnotmatch '^[0-9A-F]{64}(\|[0-9]+){13}$') { throw 'Örnek' }
        $cells=$value.Split('|')
        $result=[ordered]@{digest=$cells[0]}
        $fields='students','blocks','rooms','beds','stays','placements','charges','payments','leaves','gates','assignments','occupied','available'
        for ($i=0;$i -lt $fields.Count;$i++) { $result[$fields[$i]]=[long]$cells[$i+1] }
        return $result
    }
    function Get-StartupCounters {
        # Diğer veritabanlarının sorgu metinlerini ve oturumlarını okumadan yalnız bu hedefin dizin sayaçlarını al.
        $query=@'
IF ISNULL(HAS_PERMS_BY_NAME(NULL,NULL,'VIEW SERVER STATE'),0)<>1
    AND ISNULL(HAS_PERMS_BY_NAME(NULL,NULL,'VIEW SERVER PERFORMANCE STATE'),0)<>1
BEGIN
    SELECT 'NA';
    RETURN;
END;
SELECT ISNULL(SUM(u.user_seeks),0),ISNULL(SUM(u.user_scans),0),
       ISNULL(SUM(u.user_lookups),0),ISNULL(SUM(u.user_updates),0)
FROM sys.dm_db_index_usage_stats u JOIN sys.tables t ON t.object_id=u.object_id
WHERE u.database_id=DB_ID() AND t.schema_id=SCHEMA_ID(N'yys');
'@
        $value=((Invoke-YysSql $Database $query -Raw 2>&1) -join '').Trim()
        if ($value -eq 'NA') { return $null }
        if ($value -notmatch '^[0-9]+(\|[0-9]+){3}$') { throw 'SQL sayaçları' }
        return [long[]]$value.Split('|')
    }

    $step='Veritabanı sahipliği ve geniş örnek özeti'
    $fixture=Get-StartupFixture
    $baseline=$null
    if ($Stage -eq 'After') {
        $step='Önceki ölçüm, eşdeğer örnek, derleme türü ve tur sayısı'
        Assert-StartupFile $beforeFile
        $baseline=Get-Content -LiteralPath $beforeFile -Raw | ConvertFrom-Json
        if ($baseline.protocol -ne 1 -or $baseline.stage -ne 'Before' -or
            $baseline.configuration -cne $site.Configuration -or $baseline.rounds -ne $Rounds -or
            $baseline.fixture.digest -cne $fixture.digest) { throw 'Eşleştirme' }
    }
    $step='Başlangıç dizin sayaçları'
    $initial=Get-StartupCounters

    $step='Yerel tarayıcı ölçümü'
    $inputJson=@{db=$Database;pid=[int]$site.ProcessId;port=[int]$site.Port;selector=$ReadySelector;rounds=$Rounds} |
        ConvertTo-Json -Compress
    $node=Get-Command node -CommandType Application | Select-Object -First 1
    $process=[Diagnostics.ProcessStartInfo]::new($node.Source)
    $process.ArgumentList.Add((Join-Path $PSScriptRoot 'Measure-Startup.cjs'))
    $process.UseShellExecute=$false
    $process.CreateNoWindow=$true
    $process.RedirectStandardInput=$true
    $process.RedirectStandardOutput=$true
    $process.RedirectStandardError=$true
    $process.StandardOutputEncoding=[Text.Encoding]::UTF8
    foreach ($name in 'DEBUG','PWDEBUG','NODE_DEBUG','NODE_OPTIONS') { [void]$process.Environment.Remove($name) }
    $worker=[Diagnostics.Process]::Start($process)
    try {
        $text=$worker.StandardOutput.ReadToEndAsync()
        $errors=$worker.StandardError.ReadToEndAsync()
        $worker.StandardInput.WriteLine($inputJson)
        $worker.StandardInput.Close()
        if (!$worker.WaitForExit(300000)) { $worker.Kill($true); throw 'Süre' }
        $reply=$text.GetAwaiter().GetResult() | ConvertFrom-Json -Depth 20
        if ($worker.ExitCode -ne 0 -or !$reply.ok) {
            if ($reply.phase -match '^[a-zA-ZçÇğĞıİöÖşŞüÜ ·]{1,56}$') { $step="Tarayıcı ölçümü / $($reply.phase)" }
            throw 'Tarayıcı'
        }
        $browser=$reply.result
    } finally { $worker.Dispose() }

    $step='Sayaç farkı ve değişmeyen iş verileri'
    $final=Get-StartupCounters
    Assert-StartupSite
    if ((Get-StartupFixture).digest -cne $fixture.digest) { throw 'Veri değişti' }
    $counters=$null
    if ($null -ne $initial -and $null -ne $final) {
        $counters=[ordered]@{}
        $names='seeks','scans','lookups','updates'
        for ($i=0;$i -lt 4;$i++) {
            $delta=$final[$i]-$initial[$i]
            if ($delta -lt 0) { throw 'Dizin sayaçları sıfırlandı' }
            $counters[$names[$i]]=$delta
        }
    }
    $step='Eşleştirilmiş karşılaştırma'
    if ($browser.samples.Count -ne 4*$Rounds -or
        ($baseline -and $baseline.browser.chromeMajor -ne $browser.chromeMajor)) { throw 'Tarayıcı veya tur' }
    $changes=[ordered]@{}
    foreach ($mode in 'OturumEkrani','Giris','Onbelleksiz','Onbellekli') {
        $metrics=$browser.summary.$mode
        if ($baseline) {
            $changes[$mode]=[ordered]@{}
            foreach ($metric in 'readyMs','requests','apiRequests','apiGets','getDecodedBytes','getTransferBytes','totalTransferBytes') {
                $old=[double]$baseline.browser.summary.$mode.$metric.median
                $new=[double]$metrics.$metric.median
                $changes[$mode][$metric]=[ordered]@{
                    delta=[math]::Round($new-$old,2)
                    percent=if ($old -ne 0) {[math]::Round(($new-$old)*100/$old,2)} else {$null}
                }
            }
        }
    }
    $record=[ordered]@{
        protocol=1;stage=$Stage;configuration=$site.Configuration;rounds=$Rounds
        fixture=$fixture;sqlIndexOperations=$counters;sqlRoundsIncludingWarmup=($Rounds+1)
        browser=$browser;medianChange=$changes
    }
    $step='Yeni yerel sonuç dosyası'
    $bytes=[Text.Encoding]::UTF8.GetBytes(($record | ConvertTo-Json -Depth 16))
    $file=[IO.File]::Open($outFile,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try { $file.Write($bytes,0,$bytes.Length) } finally { $file.Dispose() }
    $completed=$true
    foreach ($mode in 'OturumEkrani','Giris','Onbelleksiz','Onbellekli') {
        $m=$browser.summary.$mode
        [pscustomobject]@{
            Durum=$mode;Tur=$Rounds;MedyanMs=$m.readyMs.median;P95Ms=$m.readyMs.p95
            ApiGet=$m.apiGets.median;GövdeBayt=$m.getDecodedBytes.median
            AktarımBayt=$m.totalTransferBytes.median;Data=$m.dataGets.max;Yatak=$m.unfilteredBedGets.max
        }
    }
    if (!$counters) { Write-Warning 'Dizin sayaçlarına erişilemiyor. Sonuç dosyasında değer yok.' }
} catch {
    if (!$completed) { throw "Ölçüm tamamlanamadı. Aşama $step." }
    throw 'Sonuç kaydedildi ancak özet gösterilemedi.'
}
