#requires -Version 7.4
# Teslim klasörleri dersin konu sırasıdır. Kurulum için yalnız Uygulama kullanılır.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
$PSNativeCommandUseErrorActionPreference=$true
$root=(Resolve-Path -LiteralPath (Split-Path $PSScriptRoot)).Path
$work=Join-Path $root ('.local/paket-'+[guid]::NewGuid().ToString('N'))
$stage=Join-Path $work 'submission'
$app=Join-Path $stage 'Uygulama'
$zip=Join-Path $work 'YYS-V3-Teslim.zip'
$groups=[ordered]@{
 '01-Proje-Raporu'=@('docs/rapor.html','docs/rapor.pdf','docs/evidence/ui/*','docs/requirements-tr.md','docs/tests-tr.md','docs/ui-actions-tr.md','docs/reads-tr.md','docs/writes-tr.md')
 '02-ER-Diyagrami'=@('docs/er.*','docs/model.json','docs/dictionary-tr.md','docs/business-rules-tr.md','scripts/Diagram.py')
 '03-Veritabani-ve-Tablolar'=@('database/00-*','database/01-*','database/02-*','database/03-*','database/04-*','database/10-tests/catalog.sql')
 '04-Ornek-Veriler'=@('database/08-*')
 '05-SQL-Sorgulari'=@('database/09-*','docs/evidence/queries.txt','docs/evidence/reports.txt')
 '06-Stored-Procedures'=@('database/05-*','database/06-triggers/02-access.sql','docs/procedures-tr.md','database/10-tests/procedures.sql')
 '07-Triggers'=@('database/06-*','docs/triggers-tr.md','database/10-tests/TR01.sql')
 '08-Transactions'=@('database/07-*','database/05-*','docs/demo-tr.md','docs/evidence/transactions.txt','docs/evidence/demo.txt')
 '09-Testler-ve-Sonuclar'=@('database/10-*','docs/tests-tr.md','docs/evidence/*','src/web/e2e/*','src/web/tests/*','tests/ApiTests/*')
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
        $files=@(($files + @('scripts/Package.ps1','README.md')) | Sort-Object -Unique)
    } elseif(Test-Path -LiteralPath Kaynaklar.txt){
        $files=Get-Content -LiteralPath Kaynaklar.txt
    } else { throw 'Kaynak listesi bulunamadı.' }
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
    foreach($group in $groups.Keys){
        foreach($pattern in $groups[$group]){
            $matchesForPattern=@($files | Where-Object {$_ -like $pattern})
            if(!$matchesForPattern.Count){ throw "Eksik kaynak $pattern" }
            foreach($file in $matchesForPattern){
                $relative=if($group -eq '08-Transactions'){$file}else{$file -replace '^docs/',''}
                Copy-YysFile "$app/$file" "$stage/$group/$relative"
            }
        }
    }
    Copy-YysFile "$app/docs/teslim-tr.md" "$stage/OKU.md"
    $list=Get-ChildItem -LiteralPath $stage -Force -File -Recurse
    $hashes=@{}
    foreach($f in $list){
        $name=[IO.Path]::GetRelativePath($stage,$f.FullName).Replace('\','/')
        $hashes[$name]=Get-YysHash $f.FullName
    }
    $hashes.Keys | Sort-Object | ForEach-Object {"$($hashes[$_])  $_"} | Set-Content "$stage/SHA256.txt"
    $hashes['SHA256.txt']=Get-YysHash "$stage/SHA256.txt"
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

    # Mevcut çıktı yalnız bu betiğin oluşturduğu teslimse arşivlenir.
    $dest=Join-Path $root 'submission'
    $final=Join-Path $root 'YYS-V3-Teslim.zip'
    if(Test-Path -LiteralPath $dest){
        $existing=Get-Item -LiteralPath $dest -Force
        if($existing.FullName -ne $dest -or ($existing.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
           !(Test-Path -LiteralPath "$dest/Uygulama/Kaynaklar.txt") -or !(Test-Path -LiteralPath "$dest/SHA256.txt")){
            throw 'Mevcut teslim klasörünün kaynağı doğrulanamadı.'
        }
    } elseif(Test-Path -LiteralPath $final){throw 'Önceki ZIP dosyasının kaynağı doğrulanamadı.'}
    if(!(Resolve-Path -LiteralPath $work).Path.StartsWith("$root\.local\paket-") -or
       (Get-Item -LiteralPath "$root/.local" -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){
        throw 'Geçici hedef proje dışında.'
    }
    if(Test-Path -LiteralPath $dest){Move-Item -LiteralPath $dest -Destination "$work/onceki"}
    if(Test-Path -LiteralPath $final){Move-Item -LiteralPath $final -Destination "$work/onceki.zip"}
    Move-Item -LiteralPath $stage -Destination $dest
    Move-Item -LiteralPath $zip -Destination $final
    Write-Output "9 konu ve uygulama. $($seen.Count) dosyanın ZIP özeti doğrulandı."
    Write-Output "$final  SHA256 $(Get-YysHash $final)"
} finally { Pop-Location }
