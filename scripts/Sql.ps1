$Root=Split-Path $PSScriptRoot
$SqlCmd=Join-Path $env:ProgramFiles 'Microsoft SQL Server\Client SDK\ODBC\180\Tools\Binn\SQLCMD.EXE'
if(!(Test-Path $SqlCmd)){$SqlCmd=(Get-Command sqlcmd -ErrorAction Stop).Source}
function Invoke-YysSql {
 param([Parameter(Mandatory)][string]$DatabaseName,[Parameter(Mandatory)][string]$Sql,[switch]$Bootstrap,[switch]$Raw)
 if($DatabaseName -cnotmatch '^YYS_V3_(Dev|Demo|Test_[a-zA-Z0-9_]{1,50}|Demo_[a-zA-Z0-9_]{1,50})$'){throw 'Geçersiz hedef'}
 $server="$env:COMPUTERNAME\SQLEXPRESS"
 $target=$DatabaseName
 if($Bootstrap){$target='master'}
 else{
 $Sql=@"
IF DB_NAME()<>N'$DatabaseName' OR CONVERT(nvarchar(128),SERVERPROPERTY('ServerName')) COLLATE Latin1_General_100_CI_AS<>N'$server' OR NOT EXISTS(SELECT 1 FROM sys.extended_properties WHERE class=0 AND name=N'YYS.Project' AND CONVERT(nvarchar(128),value)=N'yurt-v3:67ac3c4d:$DatabaseName') THROW 51000,N'Kimlik hatası',1;
SET NOCOUNT ON;
GO
$Sql
"@
 }
 $dir=New-Item -Path "$Root/.local" -ItemType Directory -Force
 $file=Join-Path $dir.FullName ("sql-"+[guid]::NewGuid()+".tmp")
 try{
 $Sql=$Sql.Replace('$(Db)',$DatabaseName).Replace('$(ServerName)',$server)
 [IO.File]::WriteAllText($file,$Sql,[Text.UTF8Encoding]::new($true))
 $flags=@()
 if($Raw){$flags=@('-h','-1','-s','|')}
 & $SqlCmd -S '.\SQLEXPRESS' -E -C -l 8 -t 90 -d $target -b -I -x -f 65001 -W @flags -i $file
 if($LASTEXITCODE){throw "SQL başarısız ($LASTEXITCODE)"}
 }finally{if(Test-Path $file){Remove-Item -LiteralPath $file}}
}
