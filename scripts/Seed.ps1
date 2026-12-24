#requires -Version 7.4
# Sql.ps1 tarafından doğrulanan tek hedefte tüm veri kümesini tek işlemde yükler.
function Get-YysSeedSql([ValidateSet('Small','Demo')][string]$Kind='Demo') {
    $files=if($Kind -eq 'Small'){'01-small.sql'}else{'01-small.sql','02-demo.sql'}
    $steps=foreach($file in $files){
        $body=Get-Content -LiteralPath "$PSScriptRoot/../database/08-seed/$file" -Raw -Encoding utf8
        if(!$body.Trim() -or $body -match '(?im)^\s*GO\s*$'){throw "Tek SQL kümesi bekleniyor. $file"}
        # İki dosyanın yerel değişkenleri farklı kapsamlarda kalır.
        "EXEC sys.sp_executesql N'"+$body.Replace("'","''")+"';"
    }
    return @"
SET XACT_ABORT ON;
SET NOCOUNT ON;
IF @@TRANCOUNT<>0 THROW 51930,N'Kurulum için ayrı bağlantı kullanın.',1;
BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @lock int, @target nvarchar(12)=N'$Kind', @stored nvarchar(12), @version smallint;
    EXEC @lock=sys.sp_getapplock @Resource=N'yys:write',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=15000;
    IF @lock<0 THROW 51930,N'Örnek veri için yazma kilidi alınamadı.',1;
    SELECT @stored=[Profile],@version=[Version] FROM dbo.SeedVersion WITH(UPDLOCK,HOLDLOCK) WHERE Id=1;

    -- Geçiş ile kurulum arasında da kayıt girilmiş olabilir.
    IF @stored IS NULL AND (
        EXISTS(SELECT 1 FROM yys.Student WITH(HOLDLOCK))
        OR EXISTS(SELECT 1 FROM yys.Block WITH(HOLDLOCK))
        OR EXISTS(SELECT 1 FROM yys.Staff WITH(HOLDLOCK))
        OR EXISTS(SELECT 1 FROM yys.Duty WITH(HOLDLOCK))
        OR EXISTS(SELECT 1 FROM yys.FeeType WITH(HOLDLOCK))
        OR EXISTS(SELECT 1 FROM yys.AuditEvent WITH(HOLDLOCK))
    )
    BEGIN
        SET @stored=N'Legacy';
        INSERT dbo.SeedVersion(Id,[Profile],[Version]) VALUES(1,@stored,0);
    END;
    IF @stored IS NULL
    BEGIN
        $($steps -join "`n")
        SET @stored=@target;
        INSERT dbo.SeedVersion(Id,[Profile],[Version]) VALUES(1,@stored,1);
    END
    ELSE IF @stored<>N'Legacy' AND (@stored<>@target OR @version<>1)
        THROW 51932,N'Örnek veri profili veya sürümü farklı. Ayrı bir hedef seçin.',1;
    COMMIT;
    SELECT @stored;
END TRY
BEGIN CATCH
    IF XACT_STATE()<>0 ROLLBACK;
    THROW;
END CATCH;
"@
}

function Invoke-YysSeed([Parameter(Mandatory)][string]$Database,[switch]$Small) {
    $kind=if($Small){'Small'}else{'Demo'}
    $result=@(Invoke-YysSql -DatabaseName $Database -Raw -Sql (Get-YysSeedSql $kind))
    if(!$result.Count -or $result[-1].Trim() -cnotin @('Legacy',$kind)){throw 'Örnek veri durumu doğrulanamadı.'}
    return $result[-1].Trim()
}
