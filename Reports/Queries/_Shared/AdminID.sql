/*
Shared part: AdminID
*/
SELECT dbo.fn_rbac_GetAdminIDsfromUserSIDs(@UserTokenSIDs) AS UserSIDs
