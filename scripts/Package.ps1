#requires -Version 7.4
# Teslim klasörleri dersin konu sırasıdır. Kurulum için yalnız Uygulama kullanılır.
[CmdletBinding()]
param([switch]$Academic)
$ErrorActionPreference='Stop'
$PSNativeCommandUseErrorActionPreference=$true
$root=(Resolve-Path -LiteralPath (Split-Path $PSScriptRoot)).Path
. "$PSScriptRoot/DocumentLinks.ps1"
if((Test-Path -LiteralPath "$root/.local") -and ((Get-Item -LiteralPath "$root/.local" -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)){
    throw 'Yerel paket yolu bağlantı olamaz.'
}
$version=(Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N').Substring(0,8)
$work=if($Academic){Join-Path $root ('.local/akademik-v3.0.2-'+$version)}else{Join-Path $root ('.local/inceleme-'+$version)}
if(Test-Path -LiteralPath $work){throw 'Paket hedefi dolu.'}
$stage=Join-Path $work 'submission'
$app=Join-Path $stage 'Uygulama'
$zip=if($Academic){Join-Path $work 'YYS-V3-v3.0.2-Akademik-Teslim.zip'}else{Join-Path $work "YYS-V3-Inceleme-$version.zip"}
$groups=[ordered]@{
 '01-Proje-Raporu'=@('docs/rapor.pdf','docs/rapor.html','docs/evidence/ui/*','docs/requirements-tr.md','docs/tests-tr.md','docs/ui-actions-tr.md','docs/reads-tr.md','docs/writes-tr.md')
 '02-ER-Diyagrami'=@('docs/er.svg','docs/er.mmd','docs/catalog-current-tr.md','docs/model.json','docs/dictionary-tr.md','docs/business-rules-tr.md','scripts/Diagram.py')
 '03-Veritabani-ve-Tablolar'=@('database/00-*','database/01-*','database/02-*','database/03-*','database/04-*','database/10-tests/catalog.sql','database/11-*','database/migrations.txt','database/catalog.txt')
 '04-Ornek-Veriler'=@('database/08-*')
 '05-SQL-Sorgulari'=@('database/09-*','docs/evidence/queries.txt','docs/evidence/reports.txt')
 '06-Stored-Procedures'=@('database/05-*','database/06-triggers/02-access.sql','docs/procedures-tr.md','database/10-tests/procedures.sql')
 '07-Triggers'=@('database/06-*','docs/triggers-tr.md','database/10-tests/TR01.sql')
 '08-Transactions'=@('database/07-*','database/05-*','docs/demo-tr.md','docs/evidence/transactions.txt','docs/evidence/demo.txt')
 '09-Testler-ve-Sonuclar'=@('docs/manual-review-phase-2-progress.md','docs/manual-review-progress.md','docs/qa-verification-tr.md','database/10-*','docs/tests-tr.md','docs/evidence/*','src/web/e2e/*','src/web/tests/*','tests/ApiTests/*')
}
function Copy-YysFile([string]$Source,[string]$Destination){
    $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Destination))
    [IO.File]::Copy($Source,$Destination,$false)
}
function Get-YysHash([string]$File){ (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash }
Push-Location $root
try {
    if(Test-Path -LiteralPath .git){
        $files=@(git -c core.quotepath=false ls-files -- .gitignore .gitattributes README.md database docs scripts src tests |
            Where-Object {$_ -ne 'docs/PROGRESS.md'})
        # Betiğin ilk paket denemesinde de kendisi ve kurulum kılavuzu bulunur.
        $files=@(($files + @('scripts/Package.ps1','scripts/DocumentLinks.ps1','README.md')) | Sort-Object -Unique)
    } elseif(Test-Path -LiteralPath Kaynaklar.txt){
        $files=Get-Content -LiteralPath Kaynaklar.txt
    } else { throw 'Kaynak listesi bulunamadı.' }
    # Sunum teslimin parçası değildir. Kaynak ZIP'ten yeniden paketlemede bulunmayabilir.
    $slides=@($files | Where-Object {$_ -match '(^|/)(sunum|presentation|slides?)[^/]*\.(pdf|html|pptx?)$'})
    $files=@($files | Where-Object {$_ -notin $slides})
    Test-YysDocumentLinks $root $files
    $null=[IO.Directory]::CreateDirectory($app)
    foreach($file in $files){
        if($file -notmatch '^(README\.md|\.gitignore|\.gitattributes|(src|tests|scripts|database|docs)/[a-zA-Z0-9_./-]+\.(md|ps1|py|cs|csproj|sql|html|js|cjs|ts|tsx|css|json|svg|mmd|png|pdf|txt))$' -or
            $file -match '(^|/)(\.|\.\.|\.git|\.local|bin|obj|node_modules|dist|coverage|test-results|TestResults|playwright-report)(/|$)|appsettings|secrets|launchSettings|\.env' -or
            ($file.EndsWith('.json') -and (Split-Path $file -Leaf) -notin 'packages.lock.json','package-lock.json','package.json','tsconfig.json','model.json')){
            throw "Kaynak listesi denetlenmeli. $file"
        }
        $source=Join-Path $root $file
        if((Get-Item -Force -LiteralPath $source).Attributes -band [IO.FileAttributes]::ReparsePoint){throw "Bağlantı kabul edilmez. $file"}
        Copy-YysFile $source (Join-Path $app $file)
    }
    $files | Set-Content -LiteralPath "$app/Kaynaklar.txt" -Encoding utf8
    $excludedHashes=@{}
    foreach($slide in $slides){
        if($slide -notmatch '^docs/[a-zA-Z0-9_.-]+\.(pdf|html|pptx?)$'){throw "Sunum yolunu inceleyin. $slide"}
        $source=Join-Path $root $slide
        if((Get-Item -Force -LiteralPath $source).Attributes -band [IO.FileAttributes]::ReparsePoint){throw "Bağlantı kabul edilmez. $slide"}
        $excludedHashes[(Get-YysHash $source)]=$slide
        Copy-YysFile $source "$work/Sunum/$(Split-Path $slide -Leaf)"
    }

    # Konu klasörleri dosya kopyaları yerine çevrimdışı bağlantılar içerir.
    $guide=Get-Content -LiteralPath "$app/docs/teslim-tr.md"
    $topics=[ordered]@{}
    foreach($line in $guide){
        if($line -match '^\|([0-9]{2}-[^|]+)\|([^|]+)\|$'){
            $topics.Add($Matches[1],$Matches[2])
        }
    }
    if($groups.Count -ne 9 -or ($topics.Keys -join ',') -cne ($groups.Keys -join ',')){throw 'Teslim başlıklarını denetleyin.'}
    $nav=foreach($group in $groups.Keys){
        '<a href="../'+$group+'/index.html">'+$group.Substring(0,2)+'</a>'
    }
    $index=@(
        $guide[0]
        ''
        'ZIP dosyasını tümüyle çıkarın. Tarayıcıda ilk bölümün index.html dosyasını açın. Üstteki numaralar dokuz bölüm arasında geçiş sağlar. Tüm bağlantılar aynı Uygulama klasöründeki dosyalara gider.'
        ''
        '[PDF rapor](Uygulama/docs/rapor.pdf) · [ER diyagramı](Uygulama/docs/er.svg) · [Veri sözlüğü](Uygulama/docs/dictionary-tr.md) · [Teslim rehberi](Uygulama/docs/teslim-tr.md)'
        ''
        '## Dokuz bölüm'
        ''
        foreach($group in $groups.Keys){
            $links=foreach($pattern in $groups[$group]){
                $matched=@($files | Where-Object {$_ -like $pattern})
                if(!$matched.Count){throw "Eksik kaynak $pattern"}
                foreach($file in $matched){'<li><a href="../Uygulama/'+$file+'">'+$file+'</a></li>'}
            }
            $heading=$group.Replace('-',' ')
            $intro=[Net.WebUtility]::HtmlEncode(($topics[$group] -replace '\[([^\]]+)\]\([^)]+\)','$1'))
            $null=[IO.Directory]::CreateDirectory("$stage/$group")
            @"
<!doctype html>
<html lang="tr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>$heading · YYS V3</title>
<style>
body{max-width:54rem;margin:3rem auto;padding:0 1rem;color:#163347;font:1rem/1.6 system-ui}
nav{display:flex;flex-wrap:wrap;gap:.6rem}nav a{padding:.3rem .7rem;background:#eaf5f1}
a{color:#00665e;overflow-wrap:anywhere}li{padding:.4rem 0;border-bottom:1px solid #d3dfe2}
</style></head><body>
<nav aria-label="Teslim bölümleri">$($nav -join ' ')</nav>
<h1>$heading</h1><p>$intro</p>
<ul>$($links -join [Environment]::NewLine)</ul>
<a href="../Uygulama/README.md">Kurulum</a> · <a href="../SHA256.txt">SHA-256</a>
</body></html>
"@ | Set-Content -LiteralPath "$stage/$group/index.html" -Encoding utf8
            "- [$heading]($group/index.html)"
        }
        ''
        '## Kurulum'
        ''
        'PowerShell 7.4 veya üzeri ile Uygulama klasöründe ilk kurulum için ./scripts/Academic.ps1 çalıştırın. Ardından ./scripts/Start.ps1 -Database YYS_V3_Demo_Academic300 -Port 5510 komutunu kullanın. Aynı kurulumda sonraki açılışlarda yalnızca ikinci komutu çalıştırın.'
        ''
        '[Ön koşullar ve alternatif veritabanı adı](Uygulama/README.md) · [Kaynak listesi](Uygulama/Kaynaklar.txt) · [Dosya özetleri](SHA256.txt)'
    )
    $index | Set-Content "$stage/OKU.md" -Encoding utf8
    $list=Get-ChildItem -LiteralPath $stage -Force -File -Recurse
    $hashes=@{}
    $byHash=@{}
    foreach($f in $list){
        $name=[IO.Path]::GetRelativePath($stage,$f.FullName).Replace('\','/')
        $hash=Get-YysHash $f.FullName
        if($excludedHashes.ContainsKey($hash)){throw "Sunum kopyası $name"}
        if($byHash.ContainsKey($hash)){throw "Yinelenen içerik $name / $($byHash[$hash])"}
        $byHash[$hash]=$name
        $hashes[$name]=$hash
    }
    $hashes.Keys | Sort-Object | ForEach-Object {"$($hashes[$_])  $_"} | Set-Content "$stage/SHA256.txt"
    $hashes['SHA256.txt']=Get-YysHash "$stage/SHA256.txt"
    if($byHash.ContainsKey($hashes['SHA256.txt'])){throw 'Özet listesi yinelendi.'}
    [IO.Compression.ZipFile]::CreateFromDirectory($stage,$zip)
    $archive=[IO.Compression.ZipFile]::OpenRead($zip)
    try {
        $seen=@{}
        foreach($entry in $archive.Entries){
            $name=$entry.FullName
            if(!$hashes.ContainsKey($name) -or $seen.ContainsKey($name)){throw "Beklenmeyen ZIP girdisi $name"}
            $stream=$entry.Open()
            try { $hash=(Get-FileHash -InputStream $stream -Algorithm SHA256).Hash }
            finally { $stream.Dispose() }
            if($hash -ne $hashes[$name]){throw "ZIP içeriği farklı. $name"}
            $seen[$name]=$true
        }
        if($seen.Count -ne $hashes.Count){throw 'ZIP eksik.'}
    } finally { $archive.Dispose() }

    $extracted=Join-Path $work 'acilan'
    [IO.Compression.ZipFile]::ExtractToDirectory($zip,$extracted)
    Test-YysDocumentLinks $extracted @($seen.Keys)
    Test-YysDocumentLinks "$extracted/Uygulama" $files
    $final=$zip
    Write-Output "9 konu ve uygulama. $($seen.Count) dosyanın ZIP özeti doğrulandı."
    Write-Output "$final  SHA256 $(Get-YysHash $final)"
} finally { Pop-Location }
