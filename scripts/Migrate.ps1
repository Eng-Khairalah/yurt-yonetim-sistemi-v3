param([Parameter(Mandatory)][string]$Database)
$ErrorActionPreference='Stop'
. "$PSScriptRoot/Sql.ps1"
$base=Get-Content -LiteralPath "$Root/database/00-bootstrap/000-init.sql" -Raw -Encoding utf8
$batch=''
$items=@()
foreach($migration in & "$PSScriptRoot/MigrationPlan.ps1"){
 $seq=$migration.Seq
 $name=$migration.Name
 $hash=$migration.Checksum
 $items+= "($seq,N'$name','$hash')"
 $sql=$migration.Sql
 $parts=[regex]::Split($sql,'(?im)^\s*GO\s*$')
 $calls=foreach($part in $parts){if($part.Trim()){"EXEC sys.sp_executesql N'"+$part.Replace("'","''")+"';"}}
 $batch+=@"
IF NOT EXISTS(SELECT 1 FROM dbo.SchemaMigration WHERE Seq=$seq)
BEGIN
 BEGIN TRY
 BEGIN TRANSACTION;
 $($calls -join "`n")
 INSERT dbo.SchemaMigration(Seq,FileName,Checksum) VALUES($seq,N'$name','$hash');
 COMMIT;
 PRINT N'Uygulandı $name';
 END TRY
 BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 THROW;
 END CATCH
END;
GO

"@
}
$guard='CREATE TABLE #expected(Seq int, FileName nvarchar(200) COLLATE Latin1_General_100_BIN2, Checksum char(64) COLLATE Latin1_General_100_BIN2);'
if($items.Count){$guard+="INSERT #expected VALUES "+($items -join ',')+';'}
$guard+="IF EXISTS(SELECT Seq,FileName COLLATE Latin1_General_100_BIN2,Checksum COLLATE Latin1_General_100_BIN2 FROM dbo.SchemaMigration EXCEPT SELECT * FROM #expected) OR ISNULL((SELECT MAX(Seq) FROM dbo.SchemaMigration),0)<>(SELECT COUNT(*) FROM dbo.SchemaMigration) THROW 51000,N'Geçiş sırası veya özeti değişti',1;`nGO`n"
Invoke-YysSql -DatabaseName $Database -Sql ($base+"`n"+$guard+$batch) -Bootstrap
