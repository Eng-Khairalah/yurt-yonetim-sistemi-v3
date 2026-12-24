#requires -Version 7.4
[CmdletBinding()]
param([string]$Folder="$PSScriptRoot/../src/web/e2e")
$ErrorActionPreference='Stop'
. "$PSScriptRoot/Contracts.ps1"
function Test-YysRejection([scriptblock]$Run,[string]$Reason){
    try {& $Run | Out-Null}
    catch {
        if(!$_.Exception.Message.Contains($Reason)){throw}
        Write-Output "L07 beklenen ret. $Reason"
        return
    }
    throw "Eksiklik yakalanamadı. $Reason"
}

# Gerçek sözleşmenin kopyasında aynı sayıda farklı işlem ve bir eksik yol.
$paths=[ordered]@{}
foreach($line in Get-Content "$PSScriptRoot/openapi.txt"){
    $method,$url=$line -split ' '
    if(!$paths.Contains($url)){$paths[$url]=[ordered]@{}}
    $paths[$url][$method.ToLowerInvariant()]=@{}
}
$doc=[pscustomobject]@{paths=([pscustomobject]$paths)}
foreach($p in $doc.paths.psobject.Properties){$p.Value=[pscustomobject]$p.Value}
Assert-YysOpenApi $doc
$doc.paths.'/api/ready'=[pscustomobject]@{post=@{}}
Test-YysRejection {Assert-YysOpenApi $doc} 'GET /api/ready'
$doc.paths.psobject.Properties.Remove('/api/ready')
Test-YysRejection {Assert-YysOpenApi $doc} 'GET /api/ready'

# Gerçek testlerin içeriğini değiştirmeden geçici bir dizinde başlıkları dene.
$plan=Get-YysSpecPlan $Folder
$trial=Join-Path "$PSScriptRoot/../.local" ("L07-"+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $trial | Out-Null
foreach($group in $plan.Keys){
    foreach($name in $plan[$group]){
        if($name -eq 'reports.spec.ts'){continue}
        $path=Join-Path $trial $name
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
        [IO.File]::WriteAllText($path,"// YYS:$group`n")
    }
}
Test-YysRejection {Get-YysSpecPlan $trial} 'Zorunlu test eksik'
[IO.File]::WriteAllText("$trial/reports.spec.ts","// YYS:reports`n")
[IO.File]::WriteAllText("$trial/extra.spec.ts","// henüz grubu yok`n")
Test-YysRejection {Get-YysSpecPlan $trial} 'Test grubu eksik'
[IO.File]::WriteAllText("$trial/extra.spec.ts","// YYS:browser`n// YYS:reports`n")
Test-YysRejection {Get-YysSpecPlan $trial} 'Test grubu eksik'
[IO.File]::WriteAllText("$trial/extra.spec.ts","// YYS:regression`n")
$extended=Get-YysSpecPlan $trial
if($extended.regression -cnotcontains 'extra.spec.ts'){throw 'Yeni test bulunamadı.'}
Write-Output 'L07 yeni test kendiliğinden toplandı.'
