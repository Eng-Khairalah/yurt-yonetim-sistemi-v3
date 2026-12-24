#requires -Version 7.4
# Varsayılan koşum iki kez gerçek Setup.ps1 kullanır. Test.ps1 zaten derlediği
# Debug çıktısı ile aynı veri yolunu doğrudan çağırır.
param([switch]$OnlyData)
$ErrorActionPreference='Stop'
$PSNativeCommandUseErrorActionPreference=$false
. "$PSScriptRoot/Site.ps1"
. "$PSScriptRoot/Sql.ps1"
. "$PSScriptRoot/Seed.ps1"
$run=[guid]::NewGuid().ToString('N')
$demo="YYS_V3_Test_M08_${run}_Demo"
$small="YYS_V3_Test_M08_${run}_Small"
$legacy="YYS_V3_Test_M08_${run}_Legacy"
$old=$env:YYS_DATABASE
$config=if($OnlyData){'Debug'}else{'Release'}

function Test-YysSeedRejection([string]$Target,[string]$Statement,[int]$Number){
    $messages=[Collections.Generic.List[string]]::new()
    try{
        Invoke-YysSql $Target $Statement -Raw 2>&1 | ForEach-Object { $messages.Add([string]$_) }
    }catch{
        if(($messages -join ' ') -notmatch "\b$Number\b"){throw "Beklenen SQL hatası doğrulanamadı. Kod $Number."}
        return
    }
    throw "Kurulumun reddedilmesi gerekiyordu. Kod $Number."
}

function Get-YysSeedSnapshot([string]$Target,[switch]$WithoutLedger){
    # Satır kimlikleri, sürümler, zamanlar ve parola karmaları sunucuda karşılaştırma
    # özetine katılır. İçerik ve özetler test raporuna yazılmaz.
    $tables='yys.Block','yys.Room','yys.Bed','yys.Student','yys.Stay','yys.Placement',
            'yys.Staff','yys.Account','yys.Duty','yys.StaffDuty','yys.GateEvent','yys.AuditEvent',
            'yys.FeeType','yys.Charge','yys.Payment','yys.PaymentReversal','yys.PaymentIntent',
            'yys.LeaveRequest','yys.LeaveStatusHistory'
    if(!$WithoutLedger){$tables+='dbo.SeedVersion'}
    $queries=foreach($table in $tables){
        "SELECT CONVERT(varchar(64),HASHBYTES('SHA2_256',ISNULL((SELECT * FROM $table ORDER BY Id FOR JSON PATH,INCLUDE_NULL_VALUES),N'[]')),2);"
    }
    $rows=@(Invoke-YysSql $Target ($queries -join ' ') -Raw)
    if($rows.Count -ne $tables.Count -or ($rows -cnotmatch '^[0-9A-F]{64}$')){throw 'Veri özeti okunamadı.'}
    return $rows -join '|'
}

function Invoke-YysDemoSetup {
    if($OnlyData){ Initialize-YysData $demo -Configuration $config | Out-Null }
    else{ & "$PSScriptRoot/Setup.ps1" -Database $demo -UseInstalledWeb | Out-Null }
}

try {
    Write-Output "M08 yalıtılmış hedefler $demo, $small, $legacy"
    & "$PSScriptRoot/Migrate.ps1" $demo | Out-Null
    # Sürüm kaydı da eklendikten sonra, COMMIT öncesinde kesintiyi canlandır.
    $insert='INSERT dbo.SeedVersion(Id,[Profile],[Version]) VALUES(1,@stored,1);'
    $statement=(Get-YysSeedSql Demo).Replace($insert, "$insert THROW 51933,N'Yalnız sınama için kesildi.',1;")
    Test-YysSeedRejection $demo $statement 51933
    Invoke-YysSql $demo @'
IF EXISTS(SELECT 1 FROM dbo.SeedVersion) OR EXISTS(SELECT 1 FROM yys.Student)
   OR EXISTS(SELECT 1 FROM yys.Block) OR EXISTS(SELECT 1 FROM yys.Staff) OR EXISTS(SELECT 1 FROM yys.Account)
   OR EXISTS(SELECT 1 FROM yys.Payment) OR EXISTS(SELECT 1 FROM yys.AuditEvent)
    THROW 51934,N'Kesilen yükleme iz bıraktı.',1;
'@
    Test-YysSeedRejection $demo "INSERT dbo.SeedVersion(Id,[Profile],[Version]) VALUES(2,N'Demo',1);" 547
    Test-YysSeedRejection $demo "EXECUTE AS USER='YysApp'; SELECT Id FROM dbo.SeedVersion; REVERT;" 229
    Write-Output 'M08 veri ve sürüm birlikte geri alındı. Tekil kayıt ve yetki sınırı doğrulandı.'

    Invoke-YysDemoSetup
    Invoke-YysSql $demo @'
IF NOT EXISTS(SELECT 1 FROM dbo.SeedVersion WHERE [Profile]=N'Demo' AND [Version]=1 AND ProvisionedAt IS NOT NULL)
   OR (SELECT COUNT(*) FROM yys.Student)<>304 OR (SELECT COUNT(*) FROM yys.Block)<>6
   OR (SELECT COUNT(*) FROM yys.Account)<>5
   OR (SELECT COUNT(*) FROM yys.Account WHERE Enabled=1 AND [Role]=N'Yönetici')<>1
   OR (SELECT COUNT(*) FROM yys.Account WHERE Enabled=1 AND [Role]=N'Bina Müdürü')<>2
   OR (SELECT COUNT(*) FROM yys.Account WHERE Enabled=1 AND [Role]=N'Öğrenci')<>2
    THROW 51934,N'Geniş küme eksik.',1;
UPDATE yys.Student SET [Number]=N'881042' WHERE [Number]=N'1042';
IF @@ROWCOUNT<>1 THROW 51934,N'Küçük küme öğrencisi bulunamadı.',1;
UPDATE yys.Student SET [Number]=N'882001' WHERE [Number]=N'2001';
IF @@ROWCOUNT<>1 THROW 51934,N'Geniş küme öğrencisi bulunamadı.',1;
UPDATE yys.Block SET Code=N'M08C' WHERE Code=N'C';
IF @@ROWCOUNT<>1 THROW 51934,N'Bina bulunamadı.',1;
'@
    $before=Get-YysSeedSnapshot $demo
    $access="$Root/.local/$demo.json"
    $fileHash=(Get-FileHash -LiteralPath $access).Hash
    $stamp=(Get-Item -LiteralPath $access).LastWriteTimeUtc
    Test-YysSeedRejection $demo (Get-YysSeedSql Small) 51932
    Invoke-YysDemoSetup
    if((Get-YysSeedSnapshot $demo) -cne $before -or (Get-FileHash -LiteralPath $access).Hash -cne $fileHash -or
       (Get-Item -LiteralPath $access).LastWriteTimeUtc -ne $stamp){throw 'Tekrar kurulum veriyi veya erişim dosyasını değiştirdi.'}
    Write-Output 'M08 iki öğrenci numarası, bina kodu, işlem geçmişi, hesaplar ve yerel erişim dosyası korundu.'

    # İki ayrı SQL bağlantısı ve iki ayrı --provision süreci aynı hedefi kurar.
    $scripts=$PSScriptRoot
    $gate=[Threading.Barrier]::new(2)
    try {
        $done=@(1,2 | ForEach-Object -Parallel {
            $ErrorActionPreference='Stop'
            . "$using:scripts/Site.ps1"
            $barrier=$using:gate
            if(!$barrier.SignalAndWait(30000)){throw 'İkinci kurulum başlamadı.'}
            Initialize-YysData $using:small -Small -Configuration $using:config | Out-Null
            'tamam'
        } -ThrottleLimit 2)
        if(($done -join ',') -cne 'tamam,tamam'){throw 'Eşzamanlı kurulum tamamlanmadı.'}
    } finally { $gate.Dispose() }
    Test-YysSeedRejection $small (Get-YysSeedSql Demo) 51932
    Invoke-YysSql $small @'
IF NOT EXISTS(SELECT 1 FROM dbo.SeedVersion WHERE [Profile]=N'Small' AND [Version]=1 AND ProvisionedAt IS NOT NULL)
   OR (SELECT COUNT(*) FROM yys.Student)<>4 OR (SELECT COUNT(*) FROM yys.Block)<>2
   OR (SELECT COUNT(*) FROM yys.Account)<>5
   OR (SELECT COUNT(*) FROM yys.Account WHERE Enabled=1 AND [Role]=N'Yönetici')<>1
   OR (SELECT COUNT(*) FROM yys.Account WHERE Enabled=1 AND [Role]=N'Bina Müdürü')<>2
   OR (SELECT COUNT(*) FROM yys.Account WHERE Enabled=1 AND [Role]=N'Öğrenci')<>2
    THROW 51934,N'Küçük küme tek bir defa kurulmadı.',1;
'@
    if(!(Test-Path -LiteralPath "$Root/.local/$small.json")){throw 'Küçük kümenin erişim dosyası yok.'}
    Write-Output 'M08 iki eşzamanlı kurulum, tek küçük küme ve iki yönde profil uyuşmazlığı doğrulandı.'

    # Geçişten sonra, örnek veri yüklenmeden önce oluşmuş ayrı bir hedefi koru.
    & "$PSScriptRoot/Migrate.ps1" $legacy | Out-Null
    Invoke-YysSql $legacy @"
INSERT yys.Staff(Code,Name) VALUES(N'K08',N'Önceki Görevli');
INSERT yys.Account(StaffId,Username,PasswordHash,[Role],Enabled)
SELECT CONVERT(int,SCOPE_IDENTITY()),N'onceki',PasswordHash,[Role],0 FROM [$demo].yys.Account WHERE Username=N'admin';
IF @@ROWCOUNT<>1 THROW 51934,N'Sınama hesabı yüklenemedi.',1;
"@
    $before=Get-YysSeedSnapshot $legacy -WithoutLedger
    Initialize-YysData $legacy -Configuration $config | Out-Null
    Initialize-YysData $legacy -Small -Configuration $config | Out-Null
    if((Get-YysSeedSnapshot $legacy -WithoutLedger) -cne $before -or (Test-Path -LiteralPath "$Root/.local/$legacy.json")){
        throw 'Geçmişi bilinmeyen hedefe müdahale edildi.'
    }
    Invoke-YysSql $legacy "IF NOT EXISTS(SELECT 1 FROM dbo.SeedVersion WHERE [Profile]=N'Legacy' AND [Version]=0 AND ProvisionedAt IS NULL) THROW 51934,N'Eski hedef sınıflandırılmadı.',1;"
    Write-Output 'M08 geçmişi bilinmeyen hedefin hesabı korundu. Yeni kayıt veya erişim dosyası oluşturulmadı.'
} finally { $env:YYS_DATABASE=$old }
