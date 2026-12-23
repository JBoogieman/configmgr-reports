/*
Pending restarts / Devices
SSMS:       DECLARE @UserSIDs nvarchar(max) = 'disabled', @CollID nvarchar(8) = N'SMS00001';
*/
SET NOCOUNT ON;
DROP TABLE IF EXISTS #Members, #Restart, #OS, #Health, #Usage;

SELECT sys.ResourceID, sys.Name0 AS Device
INTO #Members
FROM dbo.fn_rbac_FullCollectionMembership(@UserSIDs) AS fcm
INNER JOIN dbo.fn_rbac_R_System(@UserSIDs) AS sys
    ON sys.ResourceID = fcm.ResourceID
WHERE fcm.CollectionID = @CollID
  AND sys.Client0 = 1
  AND ISNULL(sys.Obsolete0, 0) = 0
  AND ISNULL(sys.Decommissioned0, 0) = 0
OPTION (USE HINT('FORCE_DEFAULT_CARDINALITY_ESTIMATION'));
CREATE CLUSTERED INDEX IX_Members ON #Members (ResourceID);

SELECT x.MachineID AS ResourceID, x.ClientState
INTO #Restart
FROM dbo.fn_rbac_CombinedDeviceResources(@UserSIDs) AS x
WHERE x.MachineID IN (SELECT m.ResourceID FROM #Members AS m)
OPTION (USE HINT('FORCE_DEFAULT_CARDINALITY_ESTIMATION'));
CREATE CLUSTERED INDEX IX_Restart ON #Restart (ResourceID);

SELECT x.ResourceID, x.Caption0, x.LastBootUpTime0
INTO #OS
FROM dbo.fn_rbac_GS_OPERATING_SYSTEM(@UserSIDs) AS x
WHERE x.ResourceID IN (SELECT m.ResourceID FROM #Members AS m)
OPTION (USE HINT('FORCE_DEFAULT_CARDINALITY_ESTIMATION'));
CREATE CLUSTERED INDEX IX_OS ON #OS (ResourceID);

SELECT x.ResourceID, x.LastActiveTime
INTO #Health
FROM dbo.fn_rbac_CH_ClientSummary(@UserSIDs) AS x
WHERE x.ResourceID IN (SELECT m.ResourceID FROM #Members AS m)
OPTION (USE HINT('FORCE_DEFAULT_CARDINALITY_ESTIMATION'));
CREATE CLUSTERED INDEX IX_Health ON #Health (ResourceID);

SELECT x.ResourceID, x.TopConsoleUser0
INTO #Usage
FROM dbo.fn_rbac_GS_SYSTEM_CONSOLE_USAGE(@UserSIDs) AS x
WHERE x.ResourceID IN (SELECT m.ResourceID FROM #Members AS m)
OPTION (USE HINT('FORCE_DEFAULT_CARDINALITY_ESTIMATION'));
CREATE CLUSTERED INDEX IX_Usage ON #Usage (ResourceID);

WITH Device_rows AS (
    SELECT
        m.Device,
        r.ClientState,
        CASE WHEN r.ClientState IS NULL THEN N'No data' WHEN r.ClientState = 0 THEN N'No' ELSE N'Yes' END AS Pending,
        CASE WHEN r.ClientState <> 0 THEN
            STUFF(CASE WHEN r.ClientState & 1 = 1 THEN N', ConfigMgr' ELSE N'' END
                + CASE WHEN r.ClientState & 2 = 2 THEN N', file rename' ELSE N'' END
                + CASE WHEN r.ClientState & 4 = 4 THEN N', Windows Update' ELSE N'' END
                + CASE WHEN r.ClientState & 8 = 8 THEN N', Windows feature' ELSE N'' END
                + CASE WHEN r.ClientState & 15 = 0 THEN N', other' ELSE N'' END, 1, 2, N'')
        END AS Reasons,
        os.LastBootUpTime0 AS LastBoot,
        CASE WHEN os.LastBootUpTime0 IS NOT NULL THEN DATEDIFF(HOUR, os.LastBootUpTime0, GETDATE()) / 24 END AS DaysUp,
        DATEADD(MINUTE, DATEDIFF(MINUTE, GETUTCDATE(), GETDATE()), h.LastActiveTime) AS LastActive,
        NULLIF(LTRIM(RTRIM(u.TopConsoleUser0)), N'') AS TopUser,
        REPLACE(os.Caption0, N'Microsoft ', N'') AS OperatingSystem
    FROM #Members AS m
    LEFT JOIN #Restart AS r
        ON r.ResourceID = m.ResourceID
    LEFT JOIN #OS AS os
        ON os.ResourceID = m.ResourceID
    LEFT JOIN #Health AS h
        ON h.ResourceID = m.ResourceID
    LEFT JOIN #Usage AS u
        ON u.ResourceID = m.ResourceID
)
SELECT
    x.Device, x.Pending, x.Reasons, x.LastBoot, x.DaysUp, x.LastActive, x.TopUser, x.OperatingSystem,
    CASE WHEN x.ClientState <> 0 THEN 1 ELSE 0 END AS IsPending,
    CASE WHEN x.ClientState & 1 = 1 THEN 1 ELSE 0 END AS IsConfigMgr,
    CASE WHEN x.ClientState & 4 = 4 THEN 1 ELSE 0 END AS IsWindowsUpdate,
    CASE WHEN x.ClientState <> 0 AND x.DaysUp >= 7 THEN 1 ELSE 0 END AS IsPendingWeek,
    CASE WHEN x.ClientState IS NULL THEN 1 ELSE 0 END AS IsNoData
FROM Device_rows AS x
ORDER BY CASE WHEN x.ClientState <> 0 THEN 0 ELSE 1 END, x.DaysUp DESC, x.Device;

DROP TABLE IF EXISTS #Members, #Restart, #OS, #Health, #Usage;
