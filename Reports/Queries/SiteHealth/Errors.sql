/*
Site health / Errors
SSMS:       DECLARE @UserSIDs nvarchar(max) = 'disabled';
*/
SELECT TOP (25)
    m.Component, m.MachineName AS Server, m.MessageID,
    COUNT(*) AS Times,
    DATEADD(MINUTE, DATEDIFF(MINUTE, GETUTCDATE(), GETDATE()), MAX(m.Time)) AS LastSeen
FROM dbo.fn_rbac_StatusMessage(@UserSIDs) AS m
WHERE m.Severity = -1073741824
  AND m.ModuleName = N'SMS Server'
  AND m.Time >= DATEADD(DAY, -7, GETUTCDATE())
  AND EXISTS (SELECT 1 FROM dbo.fn_rbac_SummarizerSiteStatus(@UserSIDs) AS s)
GROUP BY m.Component, m.MachineName, m.MessageID
ORDER BY Times DESC, m.Component, m.MessageID;
