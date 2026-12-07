/*
    PlantOPS - 03 Inventory vs target
    The data has no safety stock or target columns, so they are calculated from order history:

        average daily demand  = units ordered in the window / days in the window
        daily demand std dev  = standard deviation of units ordered per day (days with no orders count as 0)
        safety stock          = z x daily std dev x SQRT(lead time days)
        reorder point         = average daily demand x lead time days + safety stock
        target stock          = reorder point + average daily demand x review period days
        days of supply        = quantity on hand / average daily demand

    Settings (z, lead time, review period, window) come from dbo.report_settings.
    Each plant is treated as the stocking location. Snapshots are month end.
    A plant/part pair with demand but no snapshot row in a month is treated as 0 on hand.
*/

USE PlantOPS;
GO

/* Targets per plant and part */
CREATE OR ALTER VIEW rpt.inventory_targets AS
WITH window_days AS (
    SELECT d.[date]
    FROM dbo.dim_date AS d
    CROSS JOIN dbo.report_settings AS rs
    WHERE d.[date] BETWEEN rs.window_start AND rs.window_end
),
pairs AS (
    SELECT DISTINCT o.plant_id, o.part_id
    FROM dbo.fact_orders AS o
    CROSS JOIN dbo.report_settings AS rs
    WHERE o.order_date BETWEEN rs.window_start AND rs.window_end
),
daily_demand AS (
    SELECT
        pr.plant_id,
        pr.part_id,
        wd.[date],
        COALESCE(SUM(o.qty), 0) AS units
    FROM pairs AS pr
    CROSS JOIN window_days AS wd
    LEFT JOIN dbo.fact_orders AS o
           ON o.plant_id   = pr.plant_id
          AND o.part_id    = pr.part_id
          AND o.order_date = wd.[date]
    GROUP BY pr.plant_id, pr.part_id, wd.[date]
),
stats AS (
    SELECT
        plant_id,
        part_id,
        AVG(units * 1.0) AS avg_daily_demand,
        STDEV(units)     AS std_daily_demand
    FROM daily_demand
    GROUP BY plant_id, part_id
)
SELECT
    s.plant_id,
    s.part_id,
    CAST(s.avg_daily_demand AS DECIMAL(12,2))                                       AS avg_daily_demand,
    CAST(s.std_daily_demand AS DECIMAL(12,2))                                       AS std_daily_demand,
    CEILING(rs.z_score * s.std_daily_demand * SQRT(rs.lead_time_days))              AS safety_stock,
    CEILING(s.avg_daily_demand * rs.lead_time_days
            + rs.z_score * s.std_daily_demand * SQRT(rs.lead_time_days))            AS reorder_point,
    CEILING(s.avg_daily_demand * (rs.lead_time_days + rs.review_period_days)
            + rs.z_score * s.std_daily_demand * SQRT(rs.lead_time_days))            AS target_stock
FROM stats AS s
CROSS JOIN dbo.report_settings AS rs;
GO

/* Month-end position per plant and part, with status */
CREATE OR ALTER VIEW rpt.inventory_position AS
WITH month_ends AS (
    SELECT DISTINCT i.snapshot_date
    FROM dbo.fact_inventory_snapshot AS i
    CROSS JOIN dbo.report_settings AS rs
    WHERE i.snapshot_date BETWEEN rs.window_start AND rs.window_end
)
SELECT
    m.snapshot_date,
    t.plant_id,
    t.part_id,
    COALESCE(i.qty_on_hand, 0)                                   AS qty_on_hand,
    COALESCE(i.ext_cost, 0)                                      AS inventory_value,
    t.avg_daily_demand,
    t.safety_stock,
    t.reorder_point,
    t.target_stock,
    CAST(COALESCE(i.qty_on_hand, 0) / NULLIF(t.avg_daily_demand, 0) AS DECIMAL(10,1)) AS days_of_supply,
    CASE
        WHEN COALESCE(i.qty_on_hand, 0) = 0             THEN 'Out of stock'
        WHEN i.qty_on_hand < t.safety_stock             THEN 'Below safety stock'
        WHEN i.qty_on_hand > t.target_stock             THEN 'Overstock'
        ELSE 'Within target'
    END                                                           AS stock_status,
    /* value of units above target, at the snapshot unit cost */
    CASE WHEN i.qty_on_hand > t.target_stock
         THEN CAST((i.qty_on_hand - t.target_stock) * i.unit_cost AS DECIMAL(14,2))
         ELSE 0 END                                               AS excess_value
FROM month_ends AS m
CROSS JOIN rpt.inventory_targets AS t
LEFT JOIN dbo.fact_inventory_snapshot AS i
       ON i.snapshot_date = m.snapshot_date
      AND i.plant_id      = t.plant_id
      AND i.part_id       = t.part_id;
GO

/* 1. Status mix at the latest month end */
SELECT
    stock_status,
    COUNT(*)                                             AS plant_parts,
    CAST(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER () AS DECIMAL(5,1)) AS pct_of_parts,
    SUM(inventory_value)                                 AS inventory_value
FROM rpt.inventory_position
WHERE snapshot_date = (SELECT MAX(snapshot_date) FROM rpt.inventory_position)
GROUP BY stock_status
ORDER BY plant_parts DESC;

/* 2. Status trend by month end */
SELECT
    snapshot_date,
    SUM(CASE WHEN stock_status IN ('Out of stock', 'Below safety stock') THEN 1 ELSE 0 END) AS at_risk_parts,
    SUM(CASE WHEN stock_status = 'Overstock' THEN 1 ELSE 0 END)                             AS overstock_parts,
    SUM(excess_value)                                                                        AS excess_value
FROM rpt.inventory_position
GROUP BY snapshot_date
ORDER BY snapshot_date;

/* 3. Top 10 at-risk parts at the latest month end, by daily demand */
SELECT TOP (10)
    pl.plant_code,
    pr.part_number,
    pr.family,
    ip.qty_on_hand,
    ip.safety_stock,
    ip.days_of_supply,
    ip.avg_daily_demand,
    ip.stock_status
FROM rpt.inventory_position AS ip
JOIN dbo.dim_plant   AS pl ON pl.plant_id = ip.plant_id
JOIN dbo.dim_product AS pr ON pr.part_id  = ip.part_id
WHERE ip.snapshot_date = (SELECT MAX(snapshot_date) FROM rpt.inventory_position)
  AND ip.stock_status IN ('Out of stock', 'Below safety stock')
ORDER BY ip.avg_daily_demand DESC;

/* 4. Top 10 overstocked parts at the latest month end, by excess value */
SELECT TOP (10)
    pl.plant_code,
    pr.part_number,
    pr.family,
    ip.qty_on_hand,
    ip.target_stock,
    ip.days_of_supply,
    ip.excess_value
FROM rpt.inventory_position AS ip
JOIN dbo.dim_plant   AS pl ON pl.plant_id = ip.plant_id
JOIN dbo.dim_product AS pr ON pr.part_id  = ip.part_id
WHERE ip.snapshot_date = (SELECT MAX(snapshot_date) FROM rpt.inventory_position)
  AND ip.stock_status = 'Overstock'
ORDER BY ip.excess_value DESC;
GO
