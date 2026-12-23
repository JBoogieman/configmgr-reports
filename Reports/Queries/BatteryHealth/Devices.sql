/*
Battery health / Devices
SSMS:       DECLARE @UserSIDs nvarchar(max) = 'disabled', @CollID nvarchar(8) = N'SMS00001', @WornBelow nvarchar(5) = N'60', @Days nvarchar(5) = N'90';
*/
IF OBJECT_ID(N'dbo.fn_rbac_GS_CUSTOM_BATTERY_HEALTH_STATIC0') IS NOT NULL AND OBJECT_ID(N'dbo.fn_rbac_GS_CUSTOM_BATTERY_HEALTH_FULL_CHARGE0') IS NOT NULL
    AND OBJECT_ID(N'dbo.fn_rbac_GS_CUSTOM_BATTERY_HEALTH_CYCLES0') IS NOT NULL AND OBJECT_ID(N'dbo.v_HS_CUSTOM_BATTERY_HEALTH_FULL_CHARGE0') IS NOT NULL
BEGIN
    WITH
    --#include ModelNames
    ,
    --#include BatteryCollection
    ,
    --#include BatteryWmiPacks
    ,
    --#include BatteryStockPacks
    , Packs AS (
        SELECT ResourceID, PackID, DesignMWh, FullMWh, Cycles, BatteryMaker, BatterySerial, Chemistry, Inventoried, ThenFullMWh, ThenAt, Source
        FROM WmiPacks
        UNION ALL
        SELECT sp.ResourceID, sp.PackID, sp.DesignMWh, sp.FullMWh, sp.Cycles, sp.BatteryMaker, sp.BatterySerial, sp.Chemistry, sp.Inventoried, sp.ThenFullMWh, sp.ThenAt, sp.Source
        FROM StockPacks AS sp
        WHERE NOT EXISTS (SELECT 1 FROM WmiPacks AS w WHERE w.ResourceID = sp.ResourceID)
    ),
    BatteryBranch AS (
        SELECT N'No battery reported yet: hardware inventory hasn''t run since the battery classes were added, or it has no battery.' AS NoDataWhy,
               N'A battery is there but doesn''t give both capacity figures.' AS NoFiguresWhy
    ),
    --#include BatteryVerdict
    ,
    --#include BatteryRows
    SELECT r.Device, r.LastUser, r.Manufacturer, r.Family, r.Generation, r.Model, r.Status, r.StatusOrder, r.Note,
        r.Batteries, r.DesignWh, r.FullWh, r.Health, r.Lost, r.SpanDays, r.CrossBy, r.Cycles, r.BatteryMaker, r.BatterySerial,
        r.Chemistry, r.Inventoried, r.Source, r.IsWorn, r.IsWatch, r.IsGood, r.IsBadReading, r.IsNoFigure, r.HasHealth, r.IsListed,
        r.WornBelow, r.DaysUsed,
        -- The median health over the devices with a figure, for the tile: the report server has no median of its own.
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY r.Health) OVER () AS FleetMedian,
        CAST(1 AS int) AS WearClassesOn
    FROM BatteryRows AS r
    ORDER BY r.StatusOrder, r.Health, r.Device;
END
ELSE
BEGIN
    WITH
    --#include ModelNames
    ,
    --#include BatteryCollection
    ,
    --#include BatteryStockPacks
    , Packs AS (
        SELECT ResourceID, PackID, DesignMWh, FullMWh, Cycles, BatteryMaker, BatterySerial, Chemistry, Inventoried, ThenFullMWh, ThenAt, Source
        FROM StockPacks
    ),
    BatteryBranch AS (
        SELECT N'Battery wear isn''t collected: import Battery-Health.mof in Client Settings (see the reports'' README).' AS NoDataWhy,
               N'No capacity figures from the stock Battery class: import Battery-Health.mof for real ones.' AS NoFiguresWhy
    ),
    --#include BatteryVerdict
    ,
    --#include BatteryRows
    SELECT r.Device, r.LastUser, r.Manufacturer, r.Family, r.Generation, r.Model, r.Status, r.StatusOrder, r.Note,
        r.Batteries, r.DesignWh, r.FullWh, r.Health, r.Lost, r.SpanDays, r.CrossBy, r.Cycles, r.BatteryMaker, r.BatterySerial,
        r.Chemistry, r.Inventoried, r.Source, r.IsWorn, r.IsWatch, r.IsGood, r.IsBadReading, r.IsNoFigure, r.HasHealth, r.IsListed,
        r.WornBelow, r.DaysUsed,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY r.Health) OVER () AS FleetMedian,
        CAST(0 AS int) AS WearClassesOn
    FROM BatteryRows AS r
    ORDER BY r.StatusOrder, r.Health, r.Device;
END
