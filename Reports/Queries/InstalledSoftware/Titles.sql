/*
Installed software / Titles
SSMS:       DECLARE @UserSIDs nvarchar(max) = 'disabled', @CollID nvarchar(8) = N'SMS00001', @Software nvarchar(200) = N'Edge';
*/
WITH dev AS (
    SELECT sys.ResourceID
    FROM dbo.fn_rbac_FullCollectionMembership(@UserSIDs) AS fcm
    INNER JOIN dbo.fn_rbac_R_System(@UserSIDs) AS sys
        ON sys.ResourceID = fcm.ResourceID
    WHERE fcm.CollectionID = @CollID
      AND sys.Client0 = 1
      AND ISNULL(sys.Obsolete0, 0) = 0
      AND ISNULL(sys.Decommissioned0, 0) = 0
),
pat AS (
    SELECT N'%' + REPLACE(REPLACE(REPLACE(REPLACE(LTRIM(RTRIM(ISNULL(@Software, N''))), N'!', N'!!'), N'%', N'!%'), N'_', N'!_'), N'[', N'![') + N'%' AS Pattern
)
SELECT TOP (200)
    arp.DisplayName0 AS Title,
    ISNULL(arp.Version0, N'') AS Version,
    MAX(ISNULL(arp.Publisher0, N'')) AS Publisher,
    COUNT(DISTINCT arp.ResourceID) AS Devices
FROM dev
INNER JOIN dbo.fn_rbac_Add_Remove_Programs(@UserSIDs) AS arp
    ON arp.ResourceID = dev.ResourceID
CROSS JOIN pat
WHERE arp.DisplayName0 IS NOT NULL
  AND arp.DisplayName0 LIKE pat.Pattern ESCAPE N'!'
GROUP BY arp.DisplayName0, ISNULL(arp.Version0, N'')
ORDER BY COUNT(DISTINCT arp.ResourceID) DESC, arp.DisplayName0, ISNULL(arp.Version0, N'')
OPTION (RECOMPILE)
