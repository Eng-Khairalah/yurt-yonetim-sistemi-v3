-- M08. Tekil kayıt kuralı ve varsayılan zaman korunmalıdır.
IF OBJECT_ID(N'dbo.SeedVersion',N'U') IS NULL
   OR (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.SeedVersion'))<>5
   OR NOT EXISTS(SELECT 1 FROM sys.key_constraints WHERE parent_object_id=OBJECT_ID(N'dbo.SeedVersion')
                 AND name=N'PK_SeedVersion' AND [type]='PK')
   OR NOT EXISTS(SELECT 1 FROM sys.check_constraints WHERE parent_object_id=OBJECT_ID(N'dbo.SeedVersion')
                 AND name=N'CK_SeedVersion_Target' AND is_disabled=0 AND is_not_trusted=0)
   OR NOT EXISTS(SELECT 1 FROM sys.default_constraints WHERE parent_object_id=OBJECT_ID(N'dbo.SeedVersion')
                 AND name=N'DF_SeedVersion_RecordedAt')
    THROW 51900,N'Örnek veri sürüm tablosu eksik veya geçersiz.',3;

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('yys.StaffDuty')
 AND name='UX_StaffDuty_Live' AND is_unique=1 AND is_disabled=0 AND has_filter=1
 AND INDEX_COL('yys.StaffDuty',index_id,1)='StaffId' AND INDEX_COL('yys.StaffDuty',index_id,2)='StartAt'
 AND filter_definition LIKE '%CancelledAt%IS NULL%')
 THROW 51900,N'İptal edilmemiş vardiya anahtarı eksik.',1;

-- M02. Satır sürümü sistemce üretilmeli ve yordam aynı uzunluğu kabul etmelidir.
IF EXISTS (
    SELECT 1 FROM (VALUES(N'Block'),(N'Staff'),(N'Duty')) AS wanted(tbl)
    WHERE NOT EXISTS (
        SELECT 1 FROM sys.columns c
        WHERE c.object_id=OBJECT_ID(N'yys.'+wanted.tbl,N'U')
          AND c.name=N'Version' AND c.system_type_id=TYPE_ID(N'timestamp')
          AND c.max_length=8 AND c.is_nullable=0
    ) OR NOT EXISTS (
        SELECT 1 FROM sys.parameters p
        WHERE p.object_id=OBJECT_ID(N'yys.usp_'+wanted.tbl,N'P')
          AND p.name=N'@Version' AND p.system_type_id=TYPE_ID(N'binary')
          AND p.max_length=8 AND p.is_output=0
    )
) THROW 51900,N'Düzenleme sürümü veya yordam parametresi eksik.',2;

-- Mantıksal ek aday anahtarların fiziksel sırayla karşılaştırılması
IF EXISTS (
 SELECT * FROM (VALUES (N'Block',N'UQ_Block_1',N'Code'),
 (N'Student',N'UQ_Student_1',N'Number'),
 (N'Staff',N'UQ_Staff_1',N'Code'),
 (N'Duty',N'UQ_Duty_1',N'Name'),
 (N'FeeType',N'UQ_FeeType_1',N'Name'),
 (N'Room',N'UQ_Room_1',N'BlockId,Number'),
 (N'Bed',N'UQ_Bed_1',N'RoomId,Code'),
 (N'Stay',N'UQ_Stay_1',N'StudentId,StartAt'),
 (N'Placement',N'UQ_Placement_1',N'StayId,StartAt'),
 (N'Placement',N'UQ_Placement_2',N'BedId,StartAt'),
 (N'Charge',N'UQ_Charge_1',N'StayId,FeeTypeId,Period'),
 (N'Payment',N'UQ_Payment_1',N'RequestKey'),
 (N'PaymentIntent',N'UQ_PaymentIntent_RequestKey',N'RequestKey'),
 (N'PaymentReversal',N'UQ_PaymentReversal_1',N'PaymentId'),
 (N'GateEvent',N'UQ_GateEvent_1',N'StayId,EventAt'),
 (N'AccountAssignmentHistory',N'UQ_AccountAssignmentHistory_Version',N'AccountId,AccountVersion'),
 (N'Account',N'UQ_Account_2',N'Username')) AS wanted(tbl,idx,cols)
 EXCEPT
 SELECT t.name,i.name,STRING_AGG(c.name,',') WITHIN GROUP(ORDER BY ic.key_ordinal)
 FROM sys.tables t JOIN sys.indexes i ON i.object_id=t.object_id
 JOIN sys.index_columns ic ON ic.object_id=t.object_id AND i.index_id=ic.index_id
 JOIN sys.columns c ON c.object_id=t.object_id AND c.column_id=ic.column_id
 WHERE i.is_unique_constraint=1 AND i.is_disabled=0 AND t.schema_id=SCHEMA_ID('yys')
 GROUP BY t.name,i.name
) THROW 51900,N'Aday anahtarlar eşleşmiyor',1;
IF EXISTS(SELECT * FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1)
 OR EXISTS (
   SELECT * FROM (VALUES (N'Stay',N'UX_Stay_Open',N'StudentId'),
     (N'Placement',N'UX_Placement_Stay',N'StayId'),
     (N'Placement',N'UX_Placement_Bed',N'BedId'),
     (N'Account',N'UX_Account_Staff',N'StaffId'),
     (N'Account',N'UX_Account_Student',N'StudentId'),
     (N'PaymentIntent',N'UX_PaymentIntent_Open',N'AccountId')) x(tbl,idx,col)
   EXCEPT
   SELECT OBJECT_NAME(object_id),name,INDEX_COL('yys.'+OBJECT_NAME(object_id),index_id,1)
   FROM sys.indexes WHERE OBJECT_SCHEMA_NAME(object_id)='yys' AND has_filter=1 AND is_unique=1 AND is_disabled=0
 )
 THROW 51900,N'Kısıtlar etkin değil',1;
SELECT (SELECT COUNT(*) FROM sys.tables WHERE schema_id=SCHEMA_ID('yys')) AS IsTablosu,
 (SELECT COUNT(*) FROM sys.tables WHERE schema_id=SCHEMA_ID('dbo')) AS TeknikTablo,
 (SELECT COUNT(*) FROM sys.foreign_keys) AS FK,
 (SELECT COUNT(*) FROM sys.check_constraints) AS Kontrol,
 (SELECT COUNT(*) FROM sys.default_constraints WHERE SCHEMA_NAME(schema_id)='yys') AS Varsayilan,
 (SELECT COUNT(*) FROM sys.indexes WHERE OBJECT_SCHEMA_NAME(object_id)='yys' AND index_id>0 AND OBJECTPROPERTY(object_id,'IsUserTable')=1) AS Dizin,
 (SELECT COUNT(*) FROM sys.views WHERE schema_id=SCHEMA_ID('yys')) AS Gorunum,
 (SELECT COUNT(*) FROM sys.procedures WHERE schema_id=SCHEMA_ID('yys')) AS Yordam,
 (SELECT COUNT(*) FROM sys.triggers WHERE parent_class=1 AND is_ms_shipped=0) AS Tetikleyici,
 (SELECT COUNT(*) FROM dbo.SchemaMigration) AS Gecis;
