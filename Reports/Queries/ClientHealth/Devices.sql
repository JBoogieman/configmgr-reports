/*
Client health / Devices
SSMS:       DECLARE @UserSIDs nvarchar(max) = 'disabled', @CollID nvarchar(8) = N'SMS00001', @Filter nvarchar(20) = N'All';
*/
SELECT
    sys.Name0 AS Device,
    CASE WHEN ch.ResourceID IS NULL THEN N'No health data'
         WHEN ch.ClientActiveStatus = 1 THEN N'Active' ELSE N'Inactive' END AS Activity,
    ISNULL(ch.ClientStateDescription, N'') AS ClientState,
    sys.Client_Version0 AS ClientVersion,
    DATEADD(MINUTE, DATEDIFF(MINUTE, GETUTCDATE(), GETDATE()), ch.LastActiveTime) AS LastActive,
    DATEADD(MINUTE, DATEDIFF(MINUTE, GETUTCDATE(), GETDATE()), ch.LastPolicyRequest) AS LastPolicyRequest,
    DATEADD(MINUTE, DATEDIFF(MINUTE, GETUTCDATE(), GETDATE()), ch.LastHW) AS LastHardwareInventory,
    DATEADD(MINUTE, DATEDIFF(MINUTE, GETUTCDATE(), GETDATE()), ch.LastSW) AS LastSoftwareInventory,
    DATEADD(MINUTE, DATEDIFF(MINUTE, GETUTCDATE(), GETDATE()), ch.LastDDR) AS LastHeartbeat,
    DATEADD(MINUTE, DATEDIFF(MINUTE, GETUTCDATE(), GETDATE()), ch.LastHealthEvaluation) AS LastHealthCheck
FROM dbo.fn_rbac_FullCollectionMembership(@UserSIDs) AS fcm
INNER JOIN dbo.fn_rbac_R_System(@UserSIDs) AS sys
    ON sys.ResourceID = fcm.ResourceID
LEFT JOIN dbo.fn_rbac_CH_ClientSummary(@UserSIDs) AS ch
    ON ch.ResourceID = sys.ResourceID
WHERE fcm.CollectionID = @CollID
  AND sys.Client0 = 1
  AND ISNULL(sys.Obsolete0, 0) = 0
  AND ISNULL(sys.Decommissioned0, 0) = 0
  AND (   @Filter = N'All'
       OR (@Filter = N'Inactive' AND ISNULL(ch.ClientActiveStatus, 0) <> 1)
       OR (@Filter = N'Active' AND ch.ClientActiveStatus = 1)
       OR (@Filter = N'InactiveOnly' AND ch.ResourceID IS NOT NULL AND ISNULL(ch.ClientActiveStatus, 0) <> 1)
       OR (@Filter = N'NoData' AND ch.ResourceID IS NULL)
       OR (@Filter = N'Failing' AND ch.ClientStateDescription LIKE N'%/Fail%')
       OR (@Filter = N'NotSeen30' AND ch.LastActiveTime < DATEADD(DAY, -30, GETUTCDATE())))
ORDER BY
    CASE WHEN ch.ResourceID IS NULL THEN 0
         WHEN ISNULL(ch.ClientActiveStatus, 0) <> 1 THEN 1
         WHEN ch.ClientStateDescription LIKE N'%/Fail%' THEN 2 ELSE 3 END,
    ch.LastActiveTime,
    sys.Name0
OPTION (RECOMPILE)
