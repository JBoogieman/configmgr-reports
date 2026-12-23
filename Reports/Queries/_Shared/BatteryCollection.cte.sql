/*
Shared part: BatteryCollection
*/
BatterySettings AS (
    SELECT w.WornBelow, d.Days, DATEADD(DAY, -d.Days, GETDATE()) AS Since
    FROM (SELECT CASE WHEN TRY_CAST(@WornBelow AS int) BETWEEN 10 AND 95 THEN TRY_CAST(@WornBelow AS int) ELSE 60 END AS WornBelow) AS w
    CROSS JOIN (SELECT CASE WHEN TRY_CAST(@Days AS int) BETWEEN 7 AND 730 THEN TRY_CAST(@Days AS int) ELSE 90 END AS Days) AS d
),
Members AS (
    SELECT sys.ResourceID, sys.Name0 AS Device, sys.User_Name0 AS LastUser
    FROM dbo.fn_rbac_FullCollectionMembership(@UserSIDs) AS fcm
    INNER JOIN dbo.fn_rbac_R_System(@UserSIDs) AS sys
        ON sys.ResourceID = fcm.ResourceID
    WHERE fcm.CollectionID = @CollID
      AND sys.Client0 = 1
      AND ISNULL(sys.Obsolete0, 0) = 0
      AND ISNULL(sys.Decommissioned0, 0) = 0
),
Laptops AS (
    SELECT DISTINCT e.ResourceID
    FROM Members AS m
    INNER JOIN dbo.fn_rbac_GS_SYSTEM_ENCLOSURE(@UserSIDs) AS e
        ON e.ResourceID = m.ResourceID
    WHERE e.ChassisTypes0 IN (8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32)
)
