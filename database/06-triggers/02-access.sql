-- Uygulama bağlantısı her komuttan önce bu veritabanı kullanıcısına geçer.
CREATE USER YysApp WITHOUT LOGIN;
GRANT EXECUTE ON SCHEMA::yys TO YysApp;
GRANT SELECT ON SCHEMA::yys TO YysApp;
DENY SELECT ON OBJECT::yys.Account TO YysApp;
DENY INSERT,UPDATE,DELETE ON SCHEMA::yys TO YysApp;
GO
CREATE OR ALTER PROCEDURE yys.usp_Account @Username nvarchar(50) AS
 SELECT a.Id,a.Username,a.PasswordHash,a.[Role],s.Name
 FROM yys.Account a JOIN yys.Staff s ON s.Id=a.StaffId
 WHERE a.Enabled=1 AND a.Username=@Username;
GO
