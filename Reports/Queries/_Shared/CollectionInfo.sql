/*
Shared part: CollectionInfo
SSMS:       DECLARE @UserSIDs nvarchar(max) = 'disabled', @CollID nvarchar(8) = N'SMS00001';
*/
SELECT
    col.Name AS CollectionName,
    col.MemberCount
FROM dbo.fn_rbac_Collection(@UserSIDs) AS col
WHERE col.CollectionID = @CollID
