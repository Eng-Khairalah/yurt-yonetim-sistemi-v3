#requires -Version 7.4
# Referans yalnızca yeni bir sınama hedefinde geçiş dosyalarından türetilir.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
. "$PSScriptRoot/Catalog.ps1"
$reference="YYS_V3_Test_M09Ref_$([guid]::NewGuid().ToString('N'))"
& "$PSScriptRoot/Migrate.ps1" $reference | Out-Null
Assert-YysAppIsolation $reference
$rows=@(Get-YysCatalog $reference)
$path=Join-Path $Root 'database/catalog.txt'
if((Test-Path -LiteralPath $path) -and ((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint)){
    throw 'Başvuru dosyası bağlantı olamaz.'
}
[IO.File]::WriteAllText($path,($rows -join "`n")+"`n",[Text.UTF8Encoding]::new($false))
& "$PSScriptRoot/VerifyCatalog.ps1" $reference
Write-Output "M09 yeni referans hedefi $reference. database/catalog.txt farkını inceleyin."
