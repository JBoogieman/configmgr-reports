/*
Shared part: LinkCollection
SSMS:       DECLARE @UserSIDs nvarchar(max) = 'disabled', @DeviceName nvarchar(256) = N'PC001', @RecordID nvarchar(20) = N'', @FromColl nvarchar(8) = N'SMS00001';
*/
SET NOCOUNT ON;
DROP TABLE IF EXISTS #Pick;

SELECT TOP (1) sys.ResourceID
INTO #Pick
FROM dbo.fn_rbac_R_System(@UserSIDs) AS sys
WHERE sys.Name0 = @DeviceName
  AND ((ISNULL(sys.Obsolete0, 0) = 0 AND ISNULL(sys.Decommissioned0, 0) = 0) OR sys.ResourceID = TRY_CAST(@RecordID AS int))
ORDER BY CASE WHEN sys.ResourceID = TRY_CAST(@RecordID AS int) THEN 0 ELSE 1 END, ISNULL(sys.Client0, 0) DESC, sys.ResourceID DESC;

SELECT ISNULL(c.CollectionID, @FromColl) AS CollectionID, c.Name AS CollectionName
FROM (VALUES (1)) AS one (n)
OUTER APPLY (
    SELECT TOP (1) col.CollectionID, col.Name
    FROM dbo.fn_rbac_Collection(@UserSIDs) AS col
    WHERE col.CollectionType = 2
      AND col.CollectionID IN (SELECT fcm.CollectionID FROM dbo.fn_rbac_FullCollectionMembership(@UserSIDs) AS fcm
                               WHERE fcm.ResourceID IN (SELECT p.ResourceID FROM #Pick AS p))
    ORDER BY CASE WHEN col.CollectionID = @FromColl THEN 0 WHEN col.CollectionID = N'SMS00001' THEN 1 ELSE 2 END, col.MemberCount DESC, col.CollectionID
) AS c;

DROP TABLE IF EXISTS #Pick;
