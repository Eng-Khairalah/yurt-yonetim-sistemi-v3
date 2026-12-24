-- Oturum yenilenirken yalnız alıcının sayacı döner. Bildirim gövdeleri istek üzerine yüklenir.
CREATE OR ALTER PROCEDURE yys.usp_Session @IncludeUnread bit=0
AS
BEGIN
 SET NOCOUNT ON;
 SELECT Id,Username,[Role],RoleLabel,[Name],StaffId,StudentId,BlockId,BlockName,CanDecideLeave,CanDecideMove,[Version],
        CASE WHEN @IncludeUnread=1 THEN (SELECT COUNT(*) FROM yys.MyNotifications() WHERE ReadAt IS NULL) END AS Unread
 FROM yys.ActiveSession();
END;
GO
