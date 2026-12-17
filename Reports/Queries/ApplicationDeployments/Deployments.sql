/*
Application deployments / Deployments
SSMS:       DECLARE @UserSIDs nvarchar(max) = 'disabled', @CollID nvarchar(8) = N'SMS00001';
*/
WITH dep AS (
    SELECT ds.AssignmentID, ds.SoftwareName, ds.DeploymentIntent, ds.DeploymentTime
    FROM dbo.fn_rbac_DeploymentSummary(1033, @UserSIDs) AS ds
    WHERE ds.CollectionID = @CollID
      AND ds.FeatureType = 1
)
SELECT Value, Label
FROM (
    SELECT CAST(dep.AssignmentID AS nvarchar(20)) AS Value,
           CONCAT(dep.SoftwareName, CASE dep.DeploymentIntent WHEN 1 THEN N' (required)' WHEN 2 THEN N' (available)' ELSE N'' END) AS Label,
           0 AS Grp, dep.DeploymentTime
    FROM dep
    UNION ALL
    SELECT N'0', N'(no application deployments to this collection)', 1, NULL
    WHERE NOT EXISTS (SELECT 1 FROM dep)
) AS v
ORDER BY Grp, DeploymentTime DESC, Label
