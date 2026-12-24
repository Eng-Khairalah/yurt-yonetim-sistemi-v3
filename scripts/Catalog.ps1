#requires -Version 7.4
# M09 • SQL kimlikleri ve sayısal nesne numaraları kuruluma göre değişebilir.
# Adı ve tanımı karşılaştır. Uygulama verisini, parola özetini veya yerel adı dışa aktarma.
. "$PSScriptRoot/Sql.ps1"

function Get-YysCatalog {
    param([Parameter(Mandatory)][string]$Database,
        [ValidateSet('Yok','Tetikleyici','Yordam','Yetki','Kisit','Dizin')][string]$Probe='Yok')

    $plan=@(& "$PSScriptRoot/MigrationPlan.ps1")
    $history=@(Invoke-YysSql $Database 'SELECT Seq,FileName,Checksum FROM dbo.SchemaMigration ORDER BY Seq;' -Raw)
    if($history.Count -ne $plan.Count){throw 'Geçiş sayısı farklı.'}
    foreach($m in $plan){
        if($history[$m.Seq-1] -cne "$($m.Seq)|$($m.Name)|$($m.Checksum)"){
            throw "Geçiş günlüğü farklı. Sıra $($m.Seq)."
        }
    }
    if($Probe -ne 'Yok' -and $Database -cnotmatch '^YYS_V3_Test_M09_[a-f0-9]{32}$'){
        throw 'Sapma deneyi için ayrı M09 sınama hedefi zorunlu.'
    }
    $alter=switch($Probe){
        'Tetikleyici' { 'DISABLE TRIGGER yys.tr_Room ON yys.Room;' }
        'Yordam' { "EXEC(N'ALTER PROCEDURE yys.usp_Account @Username nvarchar(50) AS SELECT 0 AS Id;');" }
        'Yetki' { 'GRANT VIEW DEFINITION ON OBJECT::yys.Student TO YysApp;' }
        'Kisit' { 'ALTER TABLE yys.Student NOCHECK CONSTRAINT CK_Student;' }
        'Dizin' { 'ALTER INDEX IX_Student_Name ON yys.Student DISABLE;' }
    }
    # Denemeler ve okuma aynı bağlantıdadır. DDL dahil tüm deney geri alınır.
    $sql="SET XACT_ABORT ON; BEGIN TRANSACTION; $alter" + @'

DECLARE @objects TABLE(id int PRIMARY KEY,qualified nvarchar(520),kind char(2));
INSERT @objects
SELECT object_id,QUOTENAME(SCHEMA_NAME(schema_id))+N'.'+QUOTENAME(name),[type]
FROM sys.objects WHERE is_ms_shipped=0 AND [type] NOT IN ('PK','UQ','F','C','D','IT','S');
DECLARE @facts TABLE(kind varchar(16),item nvarchar(1024),body nvarchar(max));

INSERT @facts
SELECT 'SCHEMA',QUOTENAME(name),USER_NAME(principal_id)
FROM sys.schemas WHERE name IN (N'yys',N'dbo');
INSERT @facts
SELECT 'OBJECT',x.qualified,CONCAT(o.type_desc,N'/',COALESCE(USER_NAME(o.principal_id),N'-'))
FROM @objects x JOIN sys.objects o ON o.object_id=x.id;

-- Kimlik sayacının son değeri veridir. Başlangıç ve artış şemanın parçasıdır.
INSERT @facts
SELECT 'COLUMN',x.qualified+N'.'+QUOTENAME(c.name),
    (SELECT c.column_id,SCHEMA_NAME(t.schema_id) AS type_schema,t.name AS type_name,c.max_length,
            c.precision,c.scale,c.collation_name,c.is_nullable,c.is_identity,c.is_ansi_padded,
            CONVERT(nvarchar(80),ic.seed_value) AS seed_value,
            CONVERT(nvarchar(80),ic.increment_value) AS increment_value,ic.is_not_for_replication,
            c.is_rowguidcol,c.is_computed,cc.is_persisted,cc.definition,c.is_sparse,c.is_hidden,
            c.is_masked,c.generated_always_type
     FOR JSON PATH,INCLUDE_NULL_VALUES,WITHOUT_ARRAY_WRAPPER)
FROM @objects x JOIN sys.columns c ON c.object_id=x.id
JOIN sys.types t ON c.user_type_id=t.user_type_id
LEFT JOIN sys.identity_columns ic ON ic.object_id=x.id AND ic.column_id=c.column_id
LEFT JOIN sys.computed_columns cc ON cc.object_id=x.id AND cc.column_id=c.column_id;

-- Anahtar sırası, yön, INCLUDE sütunları, tekillik, süzgeç ve etkinlik birlikte doğrulanır.
-- İlk sürümde dbo.SchemaMigration anahtarları ve varsayılanı otomatik adlandırıldı.
INSERT @facts
SELECT 'INDEX',x.qualified+N'.'+CASE WHEN k.is_system_named=1 AND x.id=OBJECT_ID(N'dbo.SchemaMigration')
                    THEN QUOTENAME(k.type) ELSE QUOTENAME(i.name) END,
    (SELECT i.type_desc,i.is_unique,i.is_primary_key,i.is_unique_constraint,i.ignore_dup_key,
            i.is_disabled,i.has_filter,i.filter_definition,k.type AS key_type,k.is_system_named,
            (SELECT c.name,ic.key_ordinal,ic.is_descending_key,ic.is_included_column
             FROM sys.index_columns ic JOIN sys.columns c ON c.object_id=ic.object_id AND c.column_id=ic.column_id
             WHERE ic.object_id=i.object_id AND ic.index_id=i.index_id
             ORDER BY ic.index_column_id FOR JSON PATH) AS cols
     FOR JSON PATH,INCLUDE_NULL_VALUES,WITHOUT_ARRAY_WRAPPER)
FROM @objects x JOIN sys.indexes i ON i.object_id=x.id
LEFT JOIN sys.key_constraints k ON k.parent_object_id=x.id AND k.unique_index_id=i.index_id
WHERE i.index_id>0 AND i.is_hypothetical=0;
INSERT @facts
SELECT 'DEFAULT',x.qualified+N'.'+QUOTENAME(COL_NAME(x.id,d.parent_column_id)),
    CONCAT(CASE WHEN d.is_system_named=1 AND x.id=OBJECT_ID(N'dbo.SchemaMigration')
           THEN N'auto' ELSE d.name END,N'/',d.definition)
FROM @objects x JOIN sys.default_constraints d ON d.parent_object_id=x.id;
INSERT @facts
SELECT 'CHECK',x.qualified+N'.'+QUOTENAME(c.name),
    (SELECT c.parent_column_id,c.is_disabled,c.is_not_trusted,c.is_not_for_replication,c.definition
     FOR JSON PATH,INCLUDE_NULL_VALUES,WITHOUT_ARRAY_WRAPPER)
FROM @objects x JOIN sys.check_constraints c ON c.parent_object_id=x.id;
INSERT @facts
SELECT 'FK',x.qualified+N'.'+QUOTENAME(f.name),
    (SELECT ref.qualified AS target,f.delete_referential_action,f.update_referential_action,
            f.is_disabled,f.is_not_trusted,f.is_not_for_replication,
            (SELECT COL_NAME(k.parent_object_id,k.parent_column_id) AS source_col,
                    COL_NAME(k.referenced_object_id,k.referenced_column_id) AS target_col
             FROM sys.foreign_key_columns k WHERE k.constraint_object_id=f.object_id
             ORDER BY k.constraint_column_id FOR JSON PATH) AS cols
     FOR JSON PATH,INCLUDE_NULL_VALUES,WITHOUT_ARRAY_WRAPPER)
FROM @objects x JOIN sys.foreign_keys f ON f.parent_object_id=x.id
JOIN @objects ref ON ref.id=f.referenced_object_id;

-- Yordam, görünüm, işlev ve tetikleyici metni tam uzunlukta özetlenir.
INSERT @facts
SELECT 'MODULE',x.qualified,
    (SELECT m.definition,m.uses_ansi_nulls,m.uses_quoted_identifier,m.is_schema_bound,
            m.is_recompiled,m.null_on_null_input,
            CASE m.execute_as_principal_id WHEN -2 THEN N'OWNER'
                 ELSE USER_NAME(m.execute_as_principal_id) END AS execute_as
     FOR JSON PATH,INCLUDE_NULL_VALUES,WITHOUT_ARRAY_WRAPPER)
FROM @objects x JOIN sys.sql_modules m ON m.object_id=x.id;
INSERT @facts
SELECT 'TRIGGER',x.qualified,
    (SELECT parent_obj.qualified AS target,t.is_disabled,t.is_not_for_replication,t.is_instead_of_trigger,
            (SELECT e.type_desc,e.is_first,e.is_last FROM sys.trigger_events e
             WHERE e.object_id=t.object_id ORDER BY e.[type] FOR JSON PATH) AS events
     FOR JSON PATH,INCLUDE_NULL_VALUES,WITHOUT_ARRAY_WRAPPER)
FROM @objects x JOIN sys.triggers t ON t.object_id=x.id JOIN @objects parent_obj ON parent_obj.id=t.parent_id;

-- Kullanıcı ve rol üyelikleriyle birlikte GRANT, DENY ve sütun istisnaları.
-- Sunucuya ait sistem görünümü izinleri projeye ait değildir.
INSERT @facts
SELECT 'PRINCIPAL',QUOTENAME(p.name),
    (SELECT p.type_desc,p.authentication_type_desc,p.default_schema_name,
            USER_NAME(p.owning_principal_id) AS owner_name
     FOR JSON PATH,INCLUDE_NULL_VALUES,WITHOUT_ARRAY_WRAPPER)
FROM sys.database_principals p WHERE p.is_fixed_role=0 AND p.principal_id>4;
INSERT @facts
SELECT 'ROLE',QUOTENAME(USER_NAME(r.member_principal_id)),USER_NAME(r.role_principal_id)
FROM sys.database_role_members r;
INSERT @facts
SELECT 'PERMISSION',
    CONCAT(QUOTENAME(USER_NAME(p.grantee_principal_id)),N'.',p.permission_name,N'.',p.class_desc,N'.',
           CASE p.class WHEN 0 THEN N'DB' WHEN 1 THEN CONCAT(x.qualified,
               CASE WHEN p.minor_id>0 THEN N'.'+QUOTENAME(COL_NAME(p.major_id,p.minor_id)) END)
               WHEN 3 THEN QUOTENAME(SCHEMA_NAME(p.major_id)) WHEN 4 THEN QUOTENAME(USER_NAME(p.major_id))
               ELSE CONVERT(nvarchar(20),p.major_id) END),
    CONCAT(p.state_desc,N'/',USER_NAME(p.grantor_principal_id))
FROM sys.database_permissions p LEFT JOIN @objects x ON x.id=p.major_id AND p.class=1
WHERE p.class<>1 OR x.id IS NOT NULL;

-- Kendiliğinden değişen sayısal kimlikleri, satır sayılarını ve verileri kaydetme.
IF EXISTS(SELECT 1 FROM @facts WHERE item IS NULL OR body IS NULL OR LEN(item)>700)
    THROW 51965,N'Katalog satırı okunamadı.',1;
SELECT kind,CONVERT(nvarchar(700),item),CONVERT(char(64),HASHBYTES('SHA2_256',body),2)
FROM @facts;
ROLLBACK;
'@
    [string[]]$lines=@(Invoke-YysSql $Database $sql -Raw)
    if(!$lines.Count -or ($lines -cnotmatch '^[A-Z_]+\|[^|]+\|[A-F0-9]{64}$')){throw 'Katalog çıktısı okunamadı.'}
    [Array]::Sort($lines,[StringComparer]::Ordinal)
    $lines
}

function Assert-YysCatalog {
    param([string[]]$Expected,[string[]]$Actual)
    if(!$Expected.Count -or !$Actual.Count){throw 'Katalog boş.'}
    if(![Linq.Enumerable]::SequenceEqual[string]($Expected,$Actual,[StringComparer]::Ordinal)){
        $difference=Compare-Object $Expected $Actual -CaseSensitive | Select-Object -First 8 |
            ForEach-Object { $_.SideIndicator+' '+($_.InputObject -replace '\|[A-F0-9]{64}$','') }
        throw "M09 katalog farkı. $($difference -join ', ')"
    }
}

function Assert-YysAppIsolation {
    param([Parameter(Mandatory)][string]$Database)
    $sql=@'
IF NOT EXISTS(SELECT 1 FROM sys.database_principals
    WHERE name=N'YysApp' AND [type]='S' AND authentication_type=0)
    THROW 51965,N'YysApp oturumsuz veritabanı kullanıcısı olmalıdır.',2;
IF EXISTS(SELECT 1 FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1)
 OR EXISTS(SELECT 1 FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1)
 OR EXISTS(SELECT 1 FROM sys.triggers WHERE is_disabled=1 AND is_ms_shipped=0)
 OR EXISTS(SELECT 1 FROM sys.indexes WHERE is_disabled=1 AND is_hypothetical=0)
 OR EXISTS(SELECT 1 FROM sys.sql_modules m JOIN sys.objects o ON o.object_id=m.object_id
           WHERE o.is_ms_shipped=0 AND m.definition IS NULL)
    THROW 51965,N'Etkin olmayan veya incelenemeyen şema nesnesi var.',3;
DECLARE @objects TABLE(item nvarchar(520),sensitive bit);
INSERT @objects
SELECT QUOTENAME(SCHEMA_NAME(schema_id))+N'.'+QUOTENAME(name),
       IIF(name IN(N'Account',N'BlockDelegation',N'DepartureRequest',N'vActiveIdentity',N'AccountAssignmentHistory',N'PaymentIntent',N'SchemaMigration',N'SeedVersion',N'LeaveStatusHistory'),1,0)
FROM sys.objects WHERE [type] IN('U','V') AND is_ms_shipped=0;
DECLARE @columns TABLE(item nvarchar(520),col sysname,sensitive bit);
INSERT @columns
SELECT o.item,c.name,o.sensitive FROM @objects o JOIN sys.columns c ON c.object_id=OBJECT_ID(o.item);
EXECUTE AS USER=N'YysApp';
DECLARE @risk bit=0;
IF ISNULL(HAS_PERMS_BY_NAME(N'yys.usp_Account',N'OBJECT',N'EXECUTE'),0)<>1
 OR HAS_PERMS_BY_NAME(DB_NAME(),N'DATABASE',N'CONTROL')=1
 OR EXISTS(SELECT 1 FROM @objects WHERE
       HAS_PERMS_BY_NAME(item,N'OBJECT',N'INSERT')=1 OR HAS_PERMS_BY_NAME(item,N'OBJECT',N'UPDATE')=1
    OR HAS_PERMS_BY_NAME(item,N'OBJECT',N'DELETE')=1 OR HAS_PERMS_BY_NAME(item,N'OBJECT',N'ALTER')=1
    OR (sensitive=1 AND HAS_PERMS_BY_NAME(item,N'OBJECT',N'SELECT')=1))
 OR EXISTS(SELECT 1 FROM @columns WHERE
       HAS_PERMS_BY_NAME(item,N'OBJECT',N'UPDATE',col,N'COLUMN')=1
    OR (sensitive=1 AND HAS_PERMS_BY_NAME(item,N'OBJECT',N'SELECT',col,N'COLUMN')=1))
 SET @risk=1;
REVERT;
IF @risk=1 THROW 51965,N'YysApp yetki sınırı geçersiz.',4;
'@
    Invoke-YysSql $Database $sql | Out-Null
}
