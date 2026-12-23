/*
Shared part: BatteryWmiPacks
*/
WmiPacks AS (
    SELECT k.ResourceID, k.InstanceName0 AS PackID,
        CAST(s.DesignedCapacity0 AS bigint) AS DesignMWh,
        CAST(f.FullChargedCapacity0 AS bigint) AS FullMWh,
        NULLIF(c.CycleCount0, 0) AS Cycles,
        NULLIF(LTRIM(RTRIM(s.ManufactureName0)), N'') AS BatteryMaker,
        NULLIF(LTRIM(RTRIM(s.SerialNumber0)), N'') AS BatterySerial,
        -- Chemistry is four letters packed in a number, lowest byte first: "LION", "PbAc", or "LiP" with a zero byte
        -- after it (5269836 on a Lenovo, Dec 20, 2026), so zero bytes are dropped.
        CASE WHEN s.Chemistry0 > 0 THEN
            CASE UPPER(RTRIM(CONCAT(
                CHAR(NULLIF(CAST(s.Chemistry0 AS bigint) % 256, 0)), CHAR(NULLIF(CAST(s.Chemistry0 AS bigint) / 256 % 256, 0)),
                CHAR(NULLIF(CAST(s.Chemistry0 AS bigint) / 65536 % 256, 0)), CHAR(NULLIF(CAST(s.Chemistry0 AS bigint) / 16777216 % 256, 0)))))
                WHEN 'LION' THEN N'Lithium-ion' WHEN 'LI-I' THEN N'Lithium-ion'
                WHEN 'LIP' THEN N'Lithium-polymer' WHEN 'LIPO' THEN N'Lithium-polymer'
                WHEN 'NIMH' THEN N'Nickel-metal hydride' WHEN 'NICD' THEN N'Nickel-cadmium' WHEN 'PBAC' THEN N'Lead-acid'
                ELSE NULL END
        END AS Chemistry,
        ISNULL(f.TimeStamp, s.TimeStamp) AS Inventoried,
        CAST(th.FullChargedCapacity0 AS bigint) AS ThenFullMWh,
        th.TimeStamp AS ThenAt,
        N'root\wmi' AS Source
    FROM Members AS m
    INNER JOIN (
        SELECT ResourceID, InstanceName0 FROM dbo.fn_rbac_GS_CUSTOM_BATTERY_HEALTH_STATIC0(@UserSIDs)
        UNION
        SELECT ResourceID, InstanceName0 FROM dbo.fn_rbac_GS_CUSTOM_BATTERY_HEALTH_FULL_CHARGE0(@UserSIDs)
    ) AS k
        ON k.ResourceID = m.ResourceID
    LEFT JOIN dbo.fn_rbac_GS_CUSTOM_BATTERY_HEALTH_STATIC0(@UserSIDs) AS s
        ON s.ResourceID = k.ResourceID AND s.InstanceName0 = k.InstanceName0
    LEFT JOIN dbo.fn_rbac_GS_CUSTOM_BATTERY_HEALTH_FULL_CHARGE0(@UserSIDs) AS f
        ON f.ResourceID = k.ResourceID AND f.InstanceName0 = k.InstanceName0
    LEFT JOIN dbo.fn_rbac_GS_CUSTOM_BATTERY_HEALTH_CYCLES0(@UserSIDs) AS c
        ON c.ResourceID = k.ResourceID AND c.InstanceName0 = k.InstanceName0
    CROSS JOIN BatterySettings AS bs
    OUTER APPLY (
        SELECT TOP (1) h.FullChargedCapacity0, h.TimeStamp
        FROM dbo.v_HS_CUSTOM_BATTERY_HEALTH_FULL_CHARGE0 AS h
        WHERE h.ResourceID = k.ResourceID AND h.InstanceName0 = k.InstanceName0
          AND h.FullChargedCapacity0 > 0
        ORDER BY CASE WHEN h.TimeStamp <= bs.Since THEN 0 ELSE 1 END,
                 CASE WHEN h.TimeStamp <= bs.Since THEN h.TimeStamp END DESC,
                 h.TimeStamp
    ) AS th
)
