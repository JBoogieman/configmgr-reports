/*
Executive summary / Tiles
SSMS:       DECLARE @UserSIDs nvarchar(max) = 'disabled', @CollID nvarchar(8) = N'SMS00001';
*/
SET NOCOUNT ON;
DROP TABLE IF EXISTS #Members, #Health, #CIs, #Upd, #OS, #BLD, #EV, #WS;

-- 1. The collection's valid clients (V1).
SELECT sys.ResourceID, sys.Build01, sys.Operating_System_Name_and0 AS OsName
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

-- 2. One temp table per source, members only.
SELECT x.ResourceID, x.ClientActiveStatus, x.LastActiveTime
INTO #Health
FROM dbo.fn_rbac_CH_ClientSummary(@UserSIDs) AS x
WHERE x.ResourceID IN (SELECT m.ResourceID FROM #Members AS m)
OPTION (USE HINT('FORCE_DEFAULT_CARDINALITY_ESTIMATION'));
CREATE CLUSTERED INDEX IX_Health ON #Health (ResourceID);

-- Updates (V5): the update CIs that count, then each member's required ones among them.
SELECT ci.CI_ID, CASE WHEN ci.IsDeployed = 1 AND ci.IsExpired = 0 THEN 1 ELSE 0 END AS Counts
INTO #CIs
FROM dbo.fn_rbac_UpdateCIs(@UserSIDs) AS ci
WHERE ci.CIType_ID IN (1, 8);
CREATE CLUSTERED INDEX IX_CIs ON #CIs (CI_ID);

SELECT ucs.ResourceID, SUM(CASE WHEN ucs.Status = 2 AND c.Counts = 1 THEN 1 ELSE 0 END) AS MissingDeployed
INTO #Upd
FROM dbo.fn_rbac_UpdateComplianceStatus(@UserSIDs) AS ucs
INNER JOIN #CIs AS c
    ON c.CI_ID = ucs.CI_ID
WHERE ucs.ResourceID IN (SELECT m.ResourceID FROM #Members AS m)
GROUP BY ucs.ResourceID
OPTION (USE HINT('FORCE_DEFAULT_CARDINALITY_ESTIMATION'));
CREATE CLUSTERED INDEX IX_Upd ON #Upd (ResourceID);

SELECT x.ResourceID, x.WindowsDirectory0
INTO #OS
FROM dbo.fn_rbac_GS_OPERATING_SYSTEM(@UserSIDs) AS x
WHERE x.ResourceID IN (SELECT m.ResourceID FROM #Members AS m)
OPTION (USE HINT('FORCE_DEFAULT_CARDINALITY_ESTIMATION'));
CREATE CLUSTERED INDEX IX_OS ON #OS (ResourceID);

-- BitLocker (V7): both sources, members only; matched to the Windows drive below.
SELECT x.ResourceID, x.DriveLetter0, x.ProtectionStatus0
INTO #BLD
FROM dbo.fn_rbac_GS_BITLOCKER_DETAILS(@UserSIDs) AS x
WHERE x.ResourceID IN (SELECT m.ResourceID FROM #Members AS m)
OPTION (USE HINT('FORCE_DEFAULT_CARDINALITY_ESTIMATION'));
CREATE CLUSTERED INDEX IX_BLD ON #BLD (ResourceID);

SELECT x.ResourceID, x.DriveLetter0, x.ProtectionStatus0
INTO #EV
FROM dbo.fn_rbac_GS_ENCRYPTABLE_VOLUME(@UserSIDs) AS x
WHERE x.ResourceID IN (SELECT m.ResourceID FROM #Members AS m)
OPTION (USE HINT('FORCE_DEFAULT_CARDINALITY_ESTIMATION'));
CREATE CLUSTERED INDEX IX_EV ON #EV (ResourceID);

SELECT x.ResourceID, x.LastHWScan
INTO #WS
FROM dbo.fn_rbac_GS_WORKSTATION_STATUS(@UserSIDs) AS x
WHERE x.ResourceID IN (SELECT m.ResourceID FROM #Members AS m)
OPTION (USE HINT('FORCE_DEFAULT_CARDINALITY_ESTIMATION'));
CREATE CLUSTERED INDEX IX_WS ON #WS (ResourceID);

-- 3. The tiles.
SELECT
    COUNT(*) AS Devices,
    CAST(100.0 * SUM(CASE WHEN ch.ClientActiveStatus = 1 THEN 1 ELSE 0 END)
         / NULLIF(COUNT(*), 0) AS decimal(5, 1)) AS HealthPercent,
    CAST(100.0 * SUM(CASE WHEN upd.MissingDeployed = 0 THEN 1 ELSE 0 END)
         / NULLIF(COUNT(upd.ResourceID), 0) AS decimal(5, 1)) AS PatchPercent,
    COUNT(upd.ResourceID) AS PatchReporting,
    CAST(100.0 * SUM(CASE WHEN dev.OsName LIKE N'%Workstation%'
                           AND TRY_CAST(PARSENAME(dev.Build01, 1) AS int) >= 22000 THEN 1 ELSE 0 END)
         / NULLIF(SUM(CASE WHEN dev.OsName LIKE N'%Workstation%' THEN 1 ELSE 0 END), 0) AS decimal(5, 1)) AS Windows11Percent,
    SUM(CASE WHEN dev.OsName LIKE N'%Workstation%' THEN 1 ELSE 0 END) AS Workstations,
    CAST(100.0 * SUM(CASE WHEN bl.Protection = 1 THEN 1 ELSE 0 END) / NULLIF(COUNT(bl.Protection), 0) AS decimal(5, 1)) AS BitLockerPercent,
    COUNT(bl.Protection) AS BitLockerReporting,
    SUM(CASE WHEN ch.LastActiveTime < DATEADD(DAY, -30, GETUTCDATE()) THEN 1 ELSE 0 END) AS NotSeen30Days,
    MAX(ws.LastHWScan) AS NewestHardwareInventory
FROM #Members AS dev
LEFT JOIN #Health AS ch
    ON ch.ResourceID = dev.ResourceID
LEFT JOIN #Upd AS upd
    ON upd.ResourceID = dev.ResourceID
LEFT JOIN (
    SELECT os.ResourceID, COALESCE(
        (SELECT TOP (1) x.ProtectionStatus0 FROM #BLD AS x WHERE x.ResourceID = os.ResourceID AND x.DriveLetter0 = LEFT(os.WindowsDirectory0, 2)),
        (SELECT TOP (1) y.ProtectionStatus0 FROM #EV AS y WHERE y.ResourceID = os.ResourceID AND y.DriveLetter0 = LEFT(os.WindowsDirectory0, 2))) AS Protection
    FROM #OS AS os
) AS bl
    ON bl.ResourceID = dev.ResourceID
LEFT JOIN #WS AS ws
    ON ws.ResourceID = dev.ResourceID
