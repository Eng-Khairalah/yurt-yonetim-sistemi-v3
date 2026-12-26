CREATE OR ALTER PROCEDURE yys.usp_StudentRecordOptions @Id int
AS
BEGIN
 SET NOCOUNT ON;
 IF NOT EXISTS(SELECT 1 FROM yys.ActiveSession() WHERE [Role]=N'Yönetici')
  THROW 51015,N'Yönetici yetkisi gerekli.',1;
 SELECT CASE
  WHEN s.ArchivedAt IS NOT NULL THEN N'Arşiv'
  WHEN EXISTS(SELECT 1 FROM yys.Stay WHERE StudentId=@Id AND EndAt IS NULL)
    OR EXISTS(SELECT 1 FROM yys.Admission WHERE StudentId=@Id AND ClosedAt IS NULL)
    OR EXISTS(SELECT 1 FROM yys.ProgramApplication WHERE StudentId=@Id AND Status=N'Bekliyor') THEN N'Açık'
  WHEN EXISTS(SELECT 1 FROM yys.Stay WHERE StudentId=@Id)
    OR EXISTS(SELECT 1 FROM yys.Admission WHERE StudentId=@Id)
    OR EXISTS(SELECT 1 FROM yys.ProgramApplication WHERE StudentId=@Id)
    OR EXISTS(SELECT 1 FROM yys.Account WHERE StudentId=@Id)
    OR EXISTS(SELECT 1 FROM yys.Notification WHERE StudentId=@Id) THEN N'Geçmiş'
  ELSE N'Bağımsız' END AS RecordState
 FROM yys.Student s WHERE s.Id=@Id;
END;
GO
