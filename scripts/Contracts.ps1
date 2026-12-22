#requires -Version 7.4
# L07 • Beklenen işlemler bağımsız bir sözleşmedir. Yeni rota için sözleşme ayrıca incelenir.
function Assert-YysOpenApi {
    param([Parameter(Mandatory)]$Document)
    $wanted=@(Get-Content "$PSScriptRoot/openapi.txt")
    if(!$wanted.Count -or ($wanted -cnotmatch '^(GET|POST|PUT|PATCH|DELETE|HEAD|OPTIONS|TRACE) /api/[^ ]+$') -or
       ($wanted | Group-Object -CaseSensitive | Where-Object Count -gt 1)){throw 'OpenAPI sözleşmesi geçersiz.'}
    $actual=@(foreach($path in $Document.paths.psobject.Properties){
        foreach($method in $path.Value.psobject.Properties){
            if($method.Name -cin 'get','post','put','patch','delete','head','options','trace'){
                "$($method.Name.ToUpperInvariant()) $($path.Name)"
            }
        }
    })
    if(!$actual.Count){throw 'OpenAPI işlem bilgisi bulunamadı.'}
    $delta=Compare-Object $wanted $actual -CaseSensitive
    if($delta){
        $detail=$delta | ForEach-Object {"$($_.SideIndicator) $($_.InputObject)"}
        throw "OpenAPI farkı (<= eksik, => fazla). $($detail -join ', ')"
    }
    Write-Output "L07 OpenAPI $($actual.Count) yöntem ve yol doğrulandı."
}

function Get-YysSpecPlan {
    param([string]$Folder="$PSScriptRoot/../src/web/e2e")
    $dir=(Resolve-Path -LiteralPath $Folder).Path
    $groups=[ordered]@{reports=@();browser=@();regression=@()}
    $all=Get-ChildItem -LiteralPath $dir -Recurse -File -Force |
        Where-Object Name -Match '\.(spec|test)\.[cm]?[jt]sx?$'
    foreach($file in $all){
        $path=[IO.Path]::GetRelativePath($dir,$file.FullName).Replace('\','/')
        $lines=@(Get-Content -LiteralPath $file.FullName)
        if(@($lines -cmatch '^// YYS:').Count -ne 1 -or
           $lines[0] -cnotmatch '^// YYS:(reports|browser|regression)$'){
            throw "Test grubu eksik veya hatalı. $path"
        }
        $groups[$Matches[1]]+=$path
    }
    # Bunlar çalıştırma listesi değildir. Veri kümesine bağlı zorunlu kanıtların
    # silinmesini ya da farklı gruba taşınmasını engeller. Yeni dosyalar kendiliğinden bulunur.
    $required=@{
        reports='reports'
        browser='cards','classroom','labels','lifecycle','navigation','retry','signup','zoom'
        regression='context','departure','discard','freshness','report-day','smoke','versions'
    }
    foreach($group in $groups.Keys){
        foreach($name in $required[$group]){
            if($groups[$group] -cnotcontains "$name.spec.ts"){throw "Zorunlu test eksik. $group / $name"}
        }
    }
    $groups
}

function Get-YysSpecFilters {
    param([string[]]$Files)
    if(!$Files.Count){throw 'Boş grupta çalıştırma yapılamaz.'}
    foreach($path in $Files){
        # Playwright Windows yollarının / biçimini de sınar. Tam yol sonu benzer adları ayırır.
        '(^|/)e2e/'+[regex]::Escape($path)+'$'
    }
}

function Get-YysCollection {
    param([string[]]$Filters=@())
    $json=node node_modules/@playwright/test/cli.js test --list --forbid-only --reporter "$PSScriptRoot/Collection.cjs" @Filters
    if($LASTEXITCODE){throw 'Playwright testleri toplanamadı.'}
    $rows=($json -join "`n") | ConvertFrom-Json
    if(!$rows -or ($rows | Where-Object skipped)){throw 'Boş veya atlanan test bulundu.'}
    $rows
}

function Assert-YysCollection {
    param([Parameter(Mandatory)]$Plan)
    # Filtreli toplamın filtresiz koşumla aynı olduğunu gerçek test kimlikleri üzerinden doğrula.
    $all=@(Get-YysCollection)
    $ids=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach($group in $Plan.Keys){
        $files=$Plan[$group]
        $filtered=@(Get-YysCollection -Filters @(Get-YysSpecFilters $files))
        $names=@($filtered.file | Sort-Object -Unique -CaseSensitive)
        if(Compare-Object $files $names -CaseSensitive){throw "Dosya eşleşmesi başarısız. $group"}
        foreach($row in $filtered){
            if(!$row.id -or !$ids.Add("$($row.project)|$($row.id)")){throw "Çift kayıt. $($row.file)"}
        }
        Write-Output "L07 $group, $($names.Count) dosyada $($filtered.Count) sınama."
    }
    if($all.Count -ne $ids.Count){throw 'Filtreli ve filtresiz test sayıları farklı.'}
    foreach($row in $all){
        if(!$ids.Remove("$($row.project)|$($row.id)")){throw "Eksik veya yinelenen test. $($row.file)"}
    }
}
