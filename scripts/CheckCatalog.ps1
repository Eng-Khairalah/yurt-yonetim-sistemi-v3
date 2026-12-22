#requires -Version 7.4
# Hedef dışarıdan alınmaz. Deneyler yalnız yükseltilen yeni sınama kopyasında çalışır.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
. "$PSScriptRoot/Catalog.ps1"
$run=[guid]::NewGuid().ToString('N')
$database="YYS_V3_Test_M09_$run"
$trial=Join-Path "$Root/.local" "Katalog sınaması $run"
New-Item -Path "$trial/scripts","$trial/database" -ItemType Directory | Out-Null
foreach($name in 'Migrate.ps1','MigrationPlan.ps1','Sql.ps1'){
    Copy-Item -LiteralPath "$PSScriptRoot/$name" -Destination "$trial/scripts"
}
Get-ChildItem -LiteralPath "$Root/database" -Directory | Where-Object Name -Match '^0[0-6]-' |
    Copy-Item -Destination "$trial/database" -Recurse
$original=Get-Content -LiteralPath "$Root/database/migrations.txt" -TotalCount 26
[IO.File]::WriteAllText("$trial/database/migrations.txt",($original -join "`n")+"`n")
& "$trial/scripts/Migrate.ps1" $database | Out-Null
Invoke-YysSql $database "INSERT yys.Student([Number],FirstName,LastName,BirthDate) VALUES(N'991009',N'Katalog',N'Deneme','20000229');"
& "$PSScriptRoot/Migrate.ps1" $database | Out-Null
& "$PSScriptRoot/VerifyCatalog.ps1" $database

$expected=@(Get-Content -LiteralPath "$Root/database/catalog.txt" -Encoding utf8)
$probes=[ordered]@{
    Tetikleyici='TRIGGER|[yys].[tr_Room]'
    Yordam='MODULE|[yys].[usp_Account]'
    Yetki='PERMISSION|[YysApp].VIEW DEFINITION.'
    Kisit='CHECK|[yys].[Student].[CK_Student]'
    Dizin='INDEX|[yys].[Student].[IX_Student_Name]'
}
foreach($key in $probes.Keys){
    $rows=@(Get-YysCatalog $database -Probe $key)
    $rejected=$false
    try {Assert-YysCatalog $expected $rows}
    catch {
        if(!$_.Exception.Message.StartsWith('M09 katalog farkı.') -or !$_.Exception.Message.Contains($probes[$key])){throw}
        $rejected=$true
        Write-Output "$key sapması reddedildi. $($_.Exception.Message)"
    }
    if(!$rejected){throw "Katalog sapması yakalanmadı. $key"}
}
& "$PSScriptRoot/VerifyCatalog.ps1" $database
Invoke-YysSql $database "IF NOT EXISTS(SELECT 1 FROM yys.Student WHERE [Number]=N'991009' AND BirthDate='20000229') THROW 51965,N'Örnek kayıt değişti.',5;"
Write-Output "M09 yeni kurulum ve 26 geçişten yükseltilen $database eşleşti. Deneyler geri alındı."
