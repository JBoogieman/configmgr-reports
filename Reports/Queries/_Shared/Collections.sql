/*
Shared part: Collections
SSMS:       DECLARE @UserSIDs nvarchar(max) = 'disabled';
*/
SELECT
    col.CollectionID,
    col.Name + N' (' + col.CollectionID + N')' AS Label
FROM dbo.fn_rbac_Collection(@UserSIDs) AS col
WHERE col.CollectionType = 2
ORDER BY col.Name
