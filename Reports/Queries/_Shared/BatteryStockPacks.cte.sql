/*
Shared part: BatteryStockPacks
*/
StockPacks AS (
    SELECT b.ResourceID, b.DeviceID0 AS PackID,
        CAST(b.DesignCapacity0 AS bigint) AS DesignMWh,
        CAST(b.FullChargeCapacity0 AS bigint) AS FullMWh,
        CAST(NULL AS int) AS Cycles,
        CAST(NULL AS nvarchar(255)) AS BatteryMaker,
        CAST(NULL AS nvarchar(255)) AS BatterySerial,
        CASE b.Chemistry0 WHEN 3 THEN N'Lead-acid' WHEN 4 THEN N'Nickel-cadmium' WHEN 5 THEN N'Nickel-metal hydride'
            WHEN 6 THEN N'Lithium-ion' WHEN 8 THEN N'Lithium-polymer' END AS Chemistry,
        b.TimeStamp AS Inventoried,
        CAST(NULL AS bigint) AS ThenFullMWh,
        CAST(NULL AS datetime) AS ThenAt,
        N'Win32_Battery' AS Source
    FROM Members AS m
    INNER JOIN dbo.fn_rbac_GS_BATTERY(@UserSIDs) AS b
        ON b.ResourceID = m.ResourceID
)
