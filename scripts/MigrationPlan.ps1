#requires -Version 7.4
# Örnek kullanım: ./scripts/MigrationPlan.ps1 -Register 0027-yeni.sql
# Sıra yalnızca dizinden bağımsız plandan okunur. Eski dosyalara ekleme yapılmaz.
param([string]$Register)
$ErrorActionPreference='Stop'
$dir=Join-Path (Split-Path $PSScriptRoot) 'database'
$manifest=Join-Path $dir 'migrations.txt'
$lines=@(Get-Content -LiteralPath $manifest -Encoding utf8)
$released=26
if($lines.Count -lt $released){throw 'Eksik geçiş planı.'}
# 00947fa sürümünün sıra, yol ve SHA-256 değerleri. Satır sonu LF olarak alınır.
$legacy=[Text.Encoding]::UTF8.GetBytes(($lines[0..($released-1)] -join "`n"))
if([Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($legacy)) -cne '32CADBCA9D8D3C9B4EBE690E2A7741B6A5683D02A2CB21C779DFDE8114208469'){
    throw 'Yayımlanmış geçiş planı değişti.'
}

$files=[Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
foreach($folder in Get-ChildItem -LiteralPath $dir -Directory -Force | Where-Object Name -Match '^(0[1-6]|11)-'){
    foreach($file in Get-ChildItem -LiteralPath $folder.FullName -File -Filter '*.sql' -Recurse -Force){
        $files.Add([IO.Path]::GetRelativePath($dir,$file.FullName).Replace('\','/'),$file.FullName)
    }
}

# Yeni dosyayı yalnızca son sıraya al. Önce tüm dosyaları ve eski özetleri doğrula.
if($Register){
    $next=($lines.Count+1).ToString('D4')
    if($Register -cnotmatch "^$next-[a-zA-Z0-9_-]+\.sql$"){throw "Sıradaki geçiş $next- ile başlamalı."}
    $path="11-upgrades/$Register"
    if(!$files.ContainsKey($path)){throw "Geçiş dosyası bulunamadı. $path"}
    $lines+="$next $path $((Get-FileHash -LiteralPath $files[$path] -Algorithm SHA256).Hash)"
}

$plan=for($i=0;$i -lt $lines.Count;$i++){
    $id=($i+1).ToString('D4')
    if($lines[$i] -cnotmatch "^$id ([a-zA-Z0-9_-]+/[a-zA-Z0-9_-]+\.sql) ([0-9A-F]{64})$"){
        throw "Geçiş sırasında boşluk veya biçim hatası var. Beklenen sıra $id."
    }
    $name=$Matches[1]
    $hash=$Matches[2]
    if($i -ge $released -and $name -cnotmatch "^11-upgrades/$id-[a-zA-Z0-9_-]+\.sql$"){throw "Hatalı geçiş yolu. $name"}
    if($name.Length -gt 200 -or !$files.ContainsKey($name)){throw "Eksik veya geçersiz geçiş dosyası. $name"}
    $bytes=[IO.File]::ReadAllBytes($files[$name])
    if([Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)) -cne $hash){
        throw "Geçiş özeti değişti. $name"
    }
    [void]$files.Remove($name)
    $sql=[Text.UTF8Encoding]::new($false,$true).GetString($bytes).TrimStart([char]0xfeff)
    if(!$sql.Trim()){throw "Boş geçiş. $name"}
    [pscustomobject]@{Seq=$i+1;Name=$name;Checksum=$hash;Sql=$sql}
}
if($files.Count){throw "Plan dışı geçiş dosyası var. $($files.Keys -join ', ')"}
if($Register){
    if(![IO.File]::ReadAllText($manifest).EndsWith("`n")){throw 'Geçiş planı yeni satırla bitmeli.'}
    [IO.File]::AppendAllText($manifest,$lines[-1]+"`n")
    Write-Output $lines[-1]
}else{
    $plan
}
