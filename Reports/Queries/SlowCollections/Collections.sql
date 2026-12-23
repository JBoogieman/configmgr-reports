/*
Slow collections / Collections
SSMS:       DECLARE @UserSIDs nvarchar(max) = 'disabled', @Seconds nvarchar(5) = N'10';
*/
WITH Colls AS (
    SELECT
        c.SiteID, c.CollectionName, c.CollectionType, c.LimitToCollectionName, c.RefreshType, c.IsBuiltIn,
        ISNULL(c.MemberCount, 0) AS Members,
        ISNULL(c.FullEvaluationRunTime, 0) / 1000.0 AS FullSeconds,
        CASE WHEN c.RefreshType IN (4, 6) THEN ISNULL(c.IncrementalEvaluationRunTime, 0) / 1000.0 END AS IncSeconds,
        c.FullEvaluationMemberChanges AS MemberChanges,
        c.FullEvaluationLastRefreshTime AS LastFull,
        c.LastMemberChangeTime AS LastChange,
        d.Seconds
    FROM dbo.fn_rbac_Collections(@UserSIDs) AS c
    CROSS JOIN (SELECT ISNULL(NULLIF(TRY_CAST(@Seconds AS int), 0), 10) AS Seconds) AS d
    WHERE c.CollectionType IN (1, 2)
),
Flagged AS (
    SELECT
        k.SiteID, k.CollectionName, k.CollectionType, k.LimitToCollectionName, k.RefreshType, k.IsBuiltIn, k.Members,
        k.FullSeconds, k.IncSeconds, k.MemberChanges, k.LastFull, k.LastChange,
        CASE WHEN k.FullSeconds >= k.Seconds THEN 1 ELSE 0 END AS SlowFull,
        CASE WHEN k.IncSeconds >= k.Seconds THEN 1 ELSE 0 END AS SlowInc,
        CASE WHEN k.RefreshType IN (4, 6) THEN 1 ELSE 0 END AS IsInc
    FROM Colls AS k
)
SELECT
    f.CollectionName,
    f.SiteID AS CollectionID,
    CASE f.CollectionType WHEN 1 THEN N'Users' ELSE N'Devices' END AS Kind,
    f.Members,
    CASE f.RefreshType WHEN 1 THEN N'By hand' WHEN 2 THEN N'Schedule' WHEN 4 THEN N'Incremental' WHEN 6 THEN N'Schedule + incremental' ELSE N'Other' END AS Updates,
    CAST(f.FullSeconds AS decimal(9, 1)) AS FullSeconds,
    CAST(f.IncSeconds AS decimal(9, 1)) AS IncSeconds,
    f.LimitToCollectionName AS LimitedTo,
    f.MemberChanges,
    CASE WHEN f.LastFull > DATEFROMPARTS(1981, 1, 1) THEN DATEADD(MINUTE, DATEDIFF(MINUTE, GETUTCDATE(), GETDATE()), f.LastFull) END AS LastFull,
    CASE WHEN f.LastChange > DATEFROMPARTS(1981, 1, 1) THEN DATEADD(MINUTE, DATEDIFF(MINUTE, GETUTCDATE(), GETDATE()), f.LastChange) END AS LastChange,
    CASE
        WHEN f.IsBuiltIn = 1 THEN N'ConfigMgr''s own'
        WHEN f.IsInc = 1 AND f.LastChange < DATEADD(DAY, -90, GETUTCDATE()) THEN N'Turn off incremental: no member change in 90 days'
        WHEN f.SlowInc = 1 THEN N'Turn off incremental, or simplify its rules'
        WHEN f.SlowFull = 1 AND f.LimitToCollectionName IN (N'All Systems', N'All Users', N'All Users and User Groups') THEN N'Limit it to a smaller collection'
        WHEN f.SlowFull = 1 THEN N'Simplify its rules, or update it less often'
        ELSE N'' END AS Advice,
    f.SlowFull, f.SlowInc, f.IsInc,
    CASE WHEN f.SlowFull = 1 OR f.SlowInc = 1 THEN 1 ELSE 0 END AS IsSlow,
    CASE WHEN f.IsInc = 1 AND f.IsBuiltIn = 0 AND f.LastChange < DATEADD(DAY, -90, GETUTCDATE()) THEN 1 ELSE 0 END AS IsIdleInc
FROM Flagged AS f
ORDER BY CASE WHEN f.IncSeconds > f.FullSeconds THEN f.IncSeconds ELSE f.FullSeconds END DESC, f.CollectionName;
