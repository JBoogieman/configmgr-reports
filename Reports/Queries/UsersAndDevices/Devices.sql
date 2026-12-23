/*
Users and devices / Devices
SSMS:       DECLARE @UserSIDs nvarchar(max) = 'disabled', @CollID nvarchar(8) = N'SMS00001', @UserName nvarchar(200) = N'';
*/
WITH dev AS (
    SELECT sys.ResourceID, sys.Name0 AS Device,
           CASE WHEN sys.User_Name0 IS NULL THEN NULL ELSE CONCAT(sys.User_Domain0 + N'\', sys.User_Name0) END AS LastUser
    FROM dbo.fn_rbac_FullCollectionMembership(@UserSIDs) AS fcm
    INNER JOIN dbo.fn_rbac_R_System(@UserSIDs) AS sys
        ON sys.ResourceID = fcm.ResourceID
    WHERE fcm.CollectionID = @CollID
      AND sys.Client0 = 1
      AND ISNULL(sys.Obsolete0, 0) = 0
      AND ISNULL(sys.Decommissioned0, 0) = 0
),
pat AS (
    SELECT -- A name in double quotes, as a click fills it in, means exactly that name; anything else, any part of it.
           CASE WHEN LTRIM(RTRIM(ISNULL(@UserName, N''))) LIKE N'"_%"' THEN REPLACE(REPLACE(REPLACE(REPLACE(SUBSTRING(LTRIM(RTRIM(ISNULL(@UserName, N''))), 2, LEN(LTRIM(RTRIM(ISNULL(@UserName, N'')))) - 2), N'!', N'!!'), N'%', N'!%'), N'_', N'!_'), N'[', N'![')
                ELSE N'%' + REPLACE(REPLACE(REPLACE(REPLACE(LTRIM(RTRIM(ISNULL(@UserName, N''))), N'!', N'!!'), N'%', N'!%'), N'_', N'!_'), N'[', N'![') + N'%' END AS Pattern
),
pu AS (
    SELECT umr.MachineResourceID AS ResourceID,
           STRING_AGG(CAST(umr.UniqueUserName AS nvarchar(max)), N'; ') WITHIN GROUP (ORDER BY umr.UniqueUserName) AS PrimaryUsers
    FROM dev
    INNER JOIN dbo.fn_rbac_UserMachineRelationship(@UserSIDs) AS umr
        ON umr.MachineResourceID = dev.ResourceID
    WHERE umr.RelationActive = 1
    GROUP BY umr.MachineResourceID
)
SELECT
    dev.Device,
    pu.PrimaryUsers,
    dev.LastUser,
    cu.TopConsoleUser0 AS TopConsoleUser,
    lc.LastConsoleUse
FROM dev
CROSS JOIN pat
LEFT JOIN pu
    ON pu.ResourceID = dev.ResourceID
LEFT JOIN dbo.fn_rbac_GS_SYSTEM_CONSOLE_USAGE(@UserSIDs) AS cu
    ON cu.ResourceID = dev.ResourceID
OUTER APPLY (
    SELECT MAX(scu.LastConsoleUse0) AS LastConsoleUse
    FROM dbo.fn_rbac_GS_SYSTEM_CONSOLE_USER(@UserSIDs) AS scu
    WHERE scu.ResourceID = dev.ResourceID
) AS lc
WHERE LTRIM(RTRIM(ISNULL(@UserName, N''))) = N''
   OR pu.PrimaryUsers LIKE pat.Pattern ESCAPE N'!'
   -- An exact name can be one of several primary users.
   OR (LEFT(LTRIM(@UserName), 1) = N'"' AND CONCAT(N'; ', pu.PrimaryUsers, N'; ') LIKE CONCAT(N'%; ', pat.Pattern, N'; %') ESCAPE N'!')
   OR dev.LastUser LIKE pat.Pattern ESCAPE N'!'
   OR cu.TopConsoleUser0 LIKE pat.Pattern ESCAPE N'!'
ORDER BY dev.Device
OPTION (RECOMPILE)
