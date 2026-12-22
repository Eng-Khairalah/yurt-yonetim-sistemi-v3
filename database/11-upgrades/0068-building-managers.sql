CREATE OR ALTER PROCEDURE yys.usp_AccountDirectory
    @Q nvarchar(100), @Skip bigint, @Kind nvarchar(12), @BlockId int=NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS(SELECT 1 FROM yys.ActiveSession() WHERE [Role]=N'Yönetici')
        THROW 51015,N'Hesap yönetimi yetkisi gerekli.',1;
    IF @Kind=N'personel'
    BEGIN
        SELECT f.Id, f.Code AS [Number], f.[Name] FROM yys.Staff f
        WHERE NOT EXISTS(SELECT 1 FROM yys.Account WHERE StaffId=f.Id)
          AND (@Q=N'' OR CHARINDEX(@Q,f.Code)>0 OR CHARINDEX(@Q,f.[Name])>0)
        ORDER BY f.Code,f.Id OFFSET @Skip ROWS FETCH NEXT 21 ROWS ONLY;
        RETURN;
    END;
    IF @Kind=N'ogrenci'
    BEGIN
        SELECT s.Id,s.[Number],CONCAT(s.FirstName,N' ',s.LastName) AS [Name] FROM yys.Student s
        WHERE NOT EXISTS(SELECT 1 FROM yys.Account WHERE StudentId=s.Id)
          AND (@Q=N'' OR CHARINDEX(@Q,s.[Number])>0 OR CHARINDEX(@Q,CONCAT(s.FirstName,N' ',s.LastName))>0)
        ORDER BY s.[Number],s.Id OFFSET @Skip ROWS FETCH NEXT 21 ROWS ONLY;
        RETURN;
    END;
    IF @Kind IS NULL OR @Kind<>N'hesap' THROW 51004,N'Liste türü geçersiz.',1;
    SELECT a.Id,a.Username,a.[Role],a.BlockId,a.Enabled,a.CanDecideLeave,a.CanDecideMove,a.[Version],
           COALESCE(f.[Name],CONCAT(s.FirstName,N' ',s.LastName)) AS [Name]
    FROM yys.Account a LEFT JOIN yys.Student s ON s.Id=a.StudentId LEFT JOIN yys.Staff f ON f.Id=a.StaffId
    WHERE (@BlockId IS NULL OR (a.BlockId=@BlockId AND a.[Role]=N'Bina Müdürü'))
      AND (@Q=N'' OR CHARINDEX(@Q,a.Username)>0 OR CHARINDEX(@Q,f.[Name])>0
          OR CHARINDEX(@Q,CONCAT(s.FirstName,N' ',s.LastName))>0)
    ORDER BY a.Username,a.Id OFFSET @Skip ROWS FETCH NEXT 21 ROWS ONLY;
END;
GO
