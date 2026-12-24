CREATE OR ALTER TRIGGER yys.tr_StudentPhone ON yys.Student
AFTER INSERT, UPDATE AS
BEGIN
 SET NOCOUNT ON;
 IF NOT UPDATE(Phone) RETURN;
 IF EXISTS(
  SELECT 1 FROM inserted i LEFT JOIN deleted d ON d.Id=i.Id
  WHERE i.Phone IS NOT NULL AND
    (d.Phone IS NULL OR CONVERT(varbinary(48),i.Phone)<>CONVERT(varbinary(48),d.Phone))
    AND NOT (
     (DATALENGTH(i.Phone)=22 AND i.Phone COLLATE Latin1_General_100_BIN2 LIKE N'0[2-5]%' AND i.Phone COLLATE Latin1_General_100_BIN2 NOT LIKE N'%[^0-9]%')
     OR (DATALENGTH(i.Phone)=20 AND i.Phone COLLATE Latin1_General_100_BIN2 LIKE N'[2-5]%' AND i.Phone COLLATE Latin1_General_100_BIN2 NOT LIKE N'%[^0-9]%')
     OR (DATALENGTH(i.Phone) BETWEEN 18 AND 32 AND i.Phone COLLATE Latin1_General_100_BIN2 LIKE N'+[1-9]%'
         AND SUBSTRING(i.Phone,2,23) COLLATE Latin1_General_100_BIN2 NOT LIKE N'%[^0-9]%')
    )
 ) THROW 51004,N'Telefon numarasını 05XXXXXXXXX veya uluslararası +ülke kodu biçiminde girin.',1;
END;
GO
