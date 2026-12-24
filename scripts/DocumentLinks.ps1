# Yalnız depo ve kendi ürettiğimiz paket üzerinde yerel belge bağlantılarını denetle.
function Test-YysDocumentLinks([string]$Base,[string[]]$Files){
    $basePath=[IO.Path]::GetFullPath($Base)
    $checked=0
    foreach($file in $Files){
        if($file -notmatch '\.(md|html)$'){continue}
        $path=Join-Path $basePath $file
        $body=Get-Content -LiteralPath $path -Raw
        if(!$body){continue}
        foreach($hit in [regex]::Matches($body,'\]\((?<url>[^)]+)\)|(?:src|href)="(?<url>[^"]+)"')){
            $url=$hit.Groups['url'].Value
            if($url -match '^(https?://|mailto:|data:)'){continue}
            if($file -match '(^|/)src/web/index.html$' -and $url.StartsWith('/src/')){$url=$url.Substring(1)}
            $parts=$url -split '#',2
            $rel=[uri]::UnescapeDataString(($parts[0] -split '\?')[0])
            $target=if($rel){[IO.Path]::GetFullPath($rel,(Split-Path $path))}else{$path}
            $key=[IO.Path]::GetRelativePath($basePath,$target).Replace('\','/')
            if($key -cnotin $Files -or !(Test-Path -LiteralPath $target -PathType Leaf)){
                throw "Eksik belge hedefi $file → $url"
            }
            if($parts.Count -eq 2 -and $target.EndsWith('.html') -and
               !(Get-Content -LiteralPath $target -Raw).Contains('id="'+$parts[1]+'"')){
                throw "Eksik bölüm $file → $url"
            }
            $checked++
        }
    }
    if(!$checked){throw 'Bağlantı bulunamadı.'}
    Write-Output "$checked yerel bağlantı doğrulandı."
}
