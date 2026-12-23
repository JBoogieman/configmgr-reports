/*
Update windows / Windows
SSMS:       DECLARE @UserSIDs nvarchar(max) = 'disabled', @CollID nvarchar(8) = N'SMS00001', @MinMinutes nvarchar(5) = N'120';
*/
SET NOCOUNT ON;
DROP TABLE IF EXISTS #Windows, #Members, #Counts;

SELECT w.CollectionID, w.Name, w.Description, w.StartTime, w.Duration, w.RecurrenceType, w.IsGMT, w.IsEnabled, w.ServiceWindowType,
       CASE WHEN w.RecurrenceType = 1
                 AND DATEADD(MINUTE, w.Duration, w.StartTime) < CASE WHEN w.IsGMT = 1 THEN GETUTCDATE() ELSE GETDATE() END
            THEN 1 ELSE 0 END AS IsOver
INTO #Windows
FROM dbo.fn_rbac_ServiceWindow(@UserSIDs) AS w;

SELECT sys.ResourceID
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

SELECT fcm.CollectionID, COUNT(DISTINCT fcm.ResourceID) AS Devices
INTO #Counts
FROM dbo.fn_rbac_FullCollectionMembership(@UserSIDs) AS fcm
WHERE fcm.CollectionID IN (SELECT w.CollectionID FROM #Windows AS w)
  AND fcm.ResourceID IN (SELECT m.ResourceID FROM #Members AS m)
GROUP BY fcm.CollectionID
OPTION (USE HINT('FORCE_DEFAULT_CARDINALITY_ESTIMATION'));

SELECT
    c.Name AS CollectionName,
    w.Name AS WindowName,
    CASE w.ServiceWindowType WHEN 1 THEN N'All deployments' WHEN 4 THEN N'Software updates' WHEN 5 THEN N'Task sequences' ELSE N'Other' END AS WindowType,
    CASE WHEN w.IsEnabled = 0 THEN N'Turned off'
         WHEN w.IsOver = 1 THEN N'Over'
         WHEN w.ServiceWindowType IN (1, 4) AND w.Duration < d.MinMinutes THEN N'Too short'
         ELSE N'OK' END AS Status,
    w.Description AS Schedule,
    w.StartTime AS Starts,
    CASE WHEN w.IsGMT = 1 THEN N'UTC' ELSE N'Device time' END AS Clock,
    CAST(w.Duration / 60.0 AS decimal(9, 1)) AS Hours,
    n.Devices, w.CollectionID
FROM #Windows AS w
CROSS JOIN (SELECT ISNULL(NULLIF(TRY_CAST(@MinMinutes AS int), 0), 120) AS MinMinutes) AS d
INNER JOIN #Counts AS n ON n.CollectionID = w.CollectionID
INNER JOIN dbo.fn_rbac_Collection(@UserSIDs) AS c ON c.CollectionID = w.CollectionID
ORDER BY CASE WHEN w.IsEnabled = 1 AND w.IsOver = 1 THEN 0
              WHEN w.IsEnabled = 1 AND w.ServiceWindowType IN (1, 4) AND w.Duration < d.MinMinutes THEN 1
              WHEN w.IsEnabled = 0 THEN 3 ELSE 2 END, n.Devices DESC, CollectionName, WindowName;

DROP TABLE IF EXISTS #Windows, #Members, #Counts;
