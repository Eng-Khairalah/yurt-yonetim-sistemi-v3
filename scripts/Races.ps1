#requires -Version 7.0
param([Parameter(Mandatory)][string]$Database)
$ErrorActionPreference = 'Stop'
if ($Database -cnotmatch '^YYS_V3_Test_[a-zA-Z0-9_]{1,50}$') {
    throw 'Yarış testleri yalnızca YYS_V3_Test_ veritabanlarında çalışabilir.'
}
$helper = Join-Path $PSScriptRoot 'Sql.ps1'
. $helper

# Her sqlcmd bağlantısında Sql.ps1 sunucuyu, veritabanını ve sahiplik işaretini denetler.
# İki çalışan hazır olduktan sonra aynı UTC anına kadar SQL Server içinde bekler.
function Invoke-YysRace([string]$Name, [string[]]$Calls, [int]$Conflict) {
    $gate = [System.Threading.Barrier]::new(2)
    $clock = [hashtable]::Synchronized(@{})
    try {
        $rows = @(0,1 | ForEach-Object -ThrottleLimit 2 -Parallel {
            $ErrorActionPreference = 'Stop'
            $file = $using:helper
            . $file
            $ready = $using:gate
            $shared = $using:clock
            $commands = $using:Calls
            $index = $_
            if (!$ready.SignalAndWait(15000)) { throw 'İkinci çalışan hazır değil.' }
            if ($index -eq 0) {
                $shared.Start = [datetime]::UtcNow.AddSeconds(3).ToString('yyyy-MM-ddTHH:mm:ss.fff',[cultureinfo]::InvariantCulture)
            }
            if (!$ready.SignalAndWait(15000)) { throw 'Ortak başlangıç alınamadı.' }
            $batch = @"
DECLARE @start datetime2(3) = '$($shared.Start)', @errorCode int = 0;
DECLARE @ms int = DATEDIFF(millisecond, SYSUTCDATETIME(), @start);
IF @ms <= 0 OR @ms > 10000 THROW 51920, N'Bağlantı ortak başlangıç anını kaçırdı.', 1;
DECLARE @delay varchar(12) = CONVERT(varchar(12),DATEADD(millisecond,@ms,CAST('00:00:00' AS time(3))),121);
WAITFOR DELAY @delay;
DECLARE @actual datetime2(3) = SYSUTCDATETIME();
BEGIN TRY
    $($commands[$index])
END TRY
BEGIN CATCH
    SET @errorCode = ERROR_NUMBER();
END CATCH;
IF @@TRANCOUNT <> 0 OR XACT_STATE() <> 0 THROW 51921, N'Yordam açık işlem bıraktı.', 1;
SELECT CONCAT('RACE|',$index,'|',@@SPID,'|',@errorCode,'|',CONVERT(varchar(23),@actual,126));
"@
            Invoke-YysSql $using:Database $batch -Raw | Where-Object { $_ -like 'RACE|*' }
        } | ConvertFrom-Csv -Delimiter '|' -Header Tag,Side,Session,Code,Started)
    } finally {
        $gate.Dispose()
    }
    $winner = @($rows | Where-Object Code -eq '0')
    if ($rows.Count -ne 2 -or $rows[0].Session -eq $rows[1].Session -or
        $winner.Count -ne 1 -or $rows.Code -notcontains "$Conflict") {
        throw "$Name beklenen iki bağımsız oturum ve 0/$Conflict sonucu alınamadı. $($rows | ConvertTo-Json -Compress)"
    }
    $log = foreach ($row in $rows) {
        "$Name oturum=$($row.Session) taraf=$($row.Side) UTC=$($row.Started) sonuç=$($row.Code)"
    }
    return [pscustomobject]@{ Winner = [int]$winner[0].Side; Log = $log }
}

# Her çalıştırmada yeni bir bina, biri tek yataklı iki oda ve üç öğrenci.
$tag = 'R' + [guid]::NewGuid().ToString('N').Substring(0,10)
$fixture = Invoke-YysSql $Database @"
SET XACT_ABORT ON;
BEGIN TRANSACTION;
INSERT yys.Block(Code,Name) VALUES (N'$tag',N'Yarış binası $tag');
DECLARE @block int=SCOPE_IDENTITY();
INSERT yys.Room(BlockId,[Number]) VALUES (@block,N'101');
DECLARE @one int=SCOPE_IDENTITY();
INSERT yys.Room(BlockId,[Number]) VALUES (@block,N'102');
DECLARE @two int=SCOPE_IDENTITY();
INSERT yys.Bed(RoomId,Code) VALUES (@one,'01'),(@two,'01'),(@two,'02');
INSERT yys.Student([Number],FirstName,LastName,BirthDate)
VALUES (N'${tag}1',N'Öykü',N'Deneme','20050104'),(N'${tag}2',N'Çağrı',N'Deneme','20050308'),(N'${tag}3',N'İpek',N'Deneme','20050402');
INSERT yys.FeeType(Name) VALUES(N'Yarış ücreti $tag');
DECLARE @fee int=SCOPE_IDENTITY();
COMMIT;
SELECT CONCAT('IDS|',@fee,'|',
    (SELECT Id FROM yys.Student WHERE [Number]=N'${tag}1'),'|',
    (SELECT Id FROM yys.Student WHERE [Number]=N'${tag}2'),'|',
    (SELECT Id FROM yys.Student WHERE [Number]=N'${tag}3'),'|',
    (SELECT Id FROM yys.Bed WHERE RoomId=@one),'|',
    (SELECT Id FROM yys.Bed WHERE RoomId=@two AND Code='01'),'|',
    (SELECT Id FROM yys.Bed WHERE RoomId=@two AND Code='02'));
"@ -Raw
$ids = $fixture | Where-Object { $_ -match '^IDS(\|[0-9]+){7}$' }
if (!$ids) { throw 'Yarış verileri oluşturulamadı.' }
$fee,$a,$b,$c,$single,$left,$right = [int[]]($ids.Split('|')[1..7])

$race = Invoke-YysRace 'TX02-Yatak' @(
    "EXEC yys.usp_CheckIn $a,$single;",
    "EXEC yys.usp_CheckIn $b,$single;"
) 51005
$race.Log
$student = @($a,$b)[$race.Winner]
Invoke-YysSql $Database @"
IF (SELECT COUNT(*) FROM yys.Stay WHERE StudentId IN ($a,$b))<>1
 OR (SELECT COUNT(*) FROM yys.vBalances WHERE StudentId IN ($a,$b))<>1
 OR (SELECT COUNT(*) FROM yys.Placement WHERE BedId=$single)<>1
 OR NOT EXISTS(SELECT 1 FROM yys.Stay s JOIN yys.Placement p ON p.StayId=s.Id
    WHERE s.StudentId=$student AND s.EndAt IS NULL AND p.BedId=$single AND p.EndAt IS NULL)
 THROW 51922,N'TX02 tek yatak eşleşmesi hatalı.',1;
PRINT N'TX02 tek yatak için bir konaklama ve bir açık yerleştirme doğrulandı.';
"@

$race = Invoke-YysRace 'TX02-Öğrenci' @(
    "EXEC yys.usp_CheckIn $c,$left;",
    "EXEC yys.usp_CheckIn $c,$right;"
) 51002
$race.Log
$bed = @($left,$right)[$race.Winner]
$billing = Invoke-YysSql $Database @"
IF (SELECT COUNT(*) FROM yys.Stay WHERE StudentId=$c)<>1
 OR (SELECT COUNT(*) FROM yys.vBalances WHERE StudentId=$c)<>1
 OR (SELECT COUNT(*) FROM yys.Placement WHERE BedId IN ($left,$right))<>1
 OR NOT EXISTS(SELECT 1 FROM yys.Stay s JOIN yys.Placement p ON p.StayId=s.Id
    WHERE s.StudentId=$c AND s.EndAt IS NULL AND p.BedId=$bed AND p.EndAt IS NULL)
 THROW 51923,N'TX02 tek öğrenci eşleşmesi hatalı.',1;
DECLARE @stay int=(SELECT Id FROM yys.Stay WHERE StudentId=$c);
DECLARE @today date=yys.LocalNow();
DECLARE @period date=DATEFROMPARTS(YEAR(@today),MONTH(@today),1);
EXEC yys.usp_Charge @stay,$fee,@period,@today,100.00;
SELECT CONCAT('CHARGE|',Id) FROM yys.Charge WHERE StayId=@stay AND FeeTypeId=$fee;
"@ -Raw
$chargeRow = $billing | Where-Object { $_ -match '^CHARGE\|[0-9]+$' }
if (!$chargeRow) { throw 'FIN01 deneme tahakkuku oluşturulamadı.' }
$charge = [int]$chargeRow.Split('|')[1]
Write-Output 'TX02 tek öğrenci için bir konaklama ve bir açık yerleştirme doğrulandı.'

$keys = @([guid]::NewGuid(), [guid]::NewGuid())
$race = Invoke-YysRace 'FIN01-Ödeme' @(
    "EXEC yys.usp_Payment $charge,70.00,'$($keys[0])';",
    "EXEC yys.usp_Payment $charge,70.00,'$($keys[1])';"
) 51008
$race.Log
$key = $keys[$race.Winner]
Invoke-YysSql $Database @"
IF (SELECT COUNT(*) FROM yys.Payment WHERE ChargeId=$charge)<>1
 OR NOT EXISTS(SELECT 1 FROM yys.Payment WHERE ChargeId=$charge AND Amount=70 AND RequestKey='$key')
 OR NOT EXISTS(SELECT 1 FROM yys.vBalances WHERE ChargeId=$charge AND Amount=100 AND Paid=70 AND Balance=30)
 THROW 51924,N'FIN01 tahsilat sayısı veya bakiye hatalı.',1;
SELECT ChargeId,Amount,Paid,Balance FROM yys.vBalances WHERE ChargeId=$charge;
"@
