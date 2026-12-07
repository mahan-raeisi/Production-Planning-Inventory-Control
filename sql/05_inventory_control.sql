/*
    PlantOPS - 05 Inventory control
    The numbers behind the inventory section of report/analytical_report.md.
    Run after 03_inventory_targets.sql (it uses rpt.inventory_position).

    Unless a query says otherwise, "latest month end" = 2026-08-31 and the
    12-month window comes from dbo.report_settings (2025-09-01 to 2026-08-31).
*/

USE PlantOPS;
GO

/* ---------------------------------------------------------------------------
   ABC classification
   Ranked by cost of goods sold over the window (units ordered x unit cost).
   A = parts making up the first 80% of COGS, B = next 15%, C = last 5%.
--------------------------------------------------------------------------- */
CREATE OR ALTER VIEW rpt.abc_class AS
WITH part_cogs AS (
    SELECT
        o.part_id,
        SUM(o.qty)                AS units_ordered,
        SUM(o.qty * o.unit_cost)  AS cogs,
        SUM(o.qty * o.unit_price) AS revenue
    FROM dbo.fact_orders AS o
    CROSS JOIN dbo.report_settings AS rs
    WHERE o.order_date BETWEEN rs.window_start AND rs.window_end
    GROUP BY o.part_id
),
running AS (
    SELECT
        *,
        SUM(cogs) OVER (ORDER BY cogs DESC ROWS UNBOUNDED PRECEDING) / SUM(cogs) OVER () AS cum_share
    FROM part_cogs
)
SELECT
    part_id,
    units_ordered,
    cogs,
    revenue,
    cum_share,
    CASE WHEN cum_share <= 0.80 THEN 'A'
         WHEN cum_share <= 0.95 THEN 'B'
         ELSE 'C' END AS abc_class
FROM running;
GO

/* 1. ABC summary: 57 A parts carry 80% of COGS */
SELECT
    abc_class,
    COUNT(*)                                                   AS parts,
    CAST(SUM(cogs) AS DECIMAL(14,0))                           AS cogs,
    CAST(SUM(cogs) * 100.0 / SUM(SUM(cogs)) OVER () AS DECIMAL(5,1)) AS pct_of_cogs
FROM rpt.abc_class
GROUP BY abc_class
ORDER BY abc_class;

/* 2. Where the inventory money sits at the latest month end */
SELECT
    stock_status,
    COUNT(*)                                                             AS plant_parts,
    CAST(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER () AS DECIMAL(5,1))       AS pct_of_parts,
    CAST(SUM(inventory_value) AS DECIMAL(14,0))                          AS inventory_value,
    CAST(SUM(inventory_value) * 100.0 / SUM(SUM(inventory_value)) OVER () AS DECIMAL(5,1)) AS pct_of_value,
    CAST(SUM(excess_value) AS DECIMAL(14,0))                             AS excess_value
FROM rpt.inventory_position
WHERE snapshot_date = (SELECT MAX(snapshot_date) FROM rpt.inventory_position)
GROUP BY stock_status
ORDER BY inventory_value DESC;

/* 3. Actual stock vs what the stock policy would hold on average
      policy average = safety stock + half of the 30-day review quantity */
SELECT
    CAST(SUM(ip.inventory_value) AS DECIMAL(14,0))                                   AS actual_value,
    CAST(SUM(ip.safety_stock * p.std_cost) AS DECIMAL(14,0))                         AS safety_stock_value,
    CAST(SUM((ip.safety_stock + ip.avg_daily_demand * 15) * p.std_cost) AS DECIMAL(14,0)) AS policy_average_value
FROM rpt.inventory_position AS ip
JOIN dbo.dim_product AS p ON p.part_id = ip.part_id
WHERE ip.snapshot_date = (SELECT MAX(snapshot_date) FROM rpt.inventory_position);

/* 4. ABC class x stock status at the latest month end.
      If A items were protected, they would be out of stock less often than C items. */
SELECT
    a.abc_class,
    ip.stock_status,
    COUNT(*)                                     AS plant_parts,
    CAST(SUM(ip.inventory_value) AS DECIMAL(14,0)) AS inventory_value,
    CAST(SUM(ip.excess_value) AS DECIMAL(14,0))    AS excess_value
FROM rpt.inventory_position AS ip
JOIN rpt.abc_class AS a ON a.part_id = ip.part_id
WHERE ip.snapshot_date = (SELECT MAX(snapshot_date) FROM rpt.inventory_position)
GROUP BY a.abc_class, ip.stock_status
ORDER BY a.abc_class, ip.stock_status;

/* 5. Out-of-stock rate by ABC class over all 12 month ends */
SELECT
    a.abc_class,
    CAST(AVG(CASE WHEN ip.stock_status = 'Out of stock' THEN 1.0 ELSE 0 END) * 100 AS DECIMAL(5,1)) AS out_of_stock_pct,
    CAST(AVG(CASE WHEN ip.stock_status IN ('Out of stock', 'Below safety stock') THEN 1.0 ELSE 0 END) * 100 AS DECIMAL(5,1)) AS at_risk_pct
FROM rpt.inventory_position AS ip
JOIN rpt.abc_class AS a ON a.part_id = ip.part_id
GROUP BY a.abc_class
ORDER BY a.abc_class;

/* ---------------------------------------------------------------------------
   Shortage
--------------------------------------------------------------------------- */

/* 6. Shortage exposure at the latest month end:
      - daily demand sitting on short positions, in units and at list price
      - what it costs (at standard cost) to bring them back to safety stock and to the reorder point */
SELECT
    ip.stock_status,
    COUNT(*)                                                                         AS plant_parts,
    CAST(SUM(ip.avg_daily_demand) AS DECIMAL(10,1))                                  AS daily_demand_units,
    CAST(SUM(ip.avg_daily_demand * p.list_price) AS DECIMAL(14,0))                   AS daily_demand_value,
    SUM(ip.safety_stock - ip.qty_on_hand)                                            AS units_to_safety_stock,
    CAST(SUM((ip.safety_stock - ip.qty_on_hand) * p.std_cost) AS DECIMAL(14,0))      AS cost_to_safety_stock,
    CAST(SUM((ip.reorder_point - ip.qty_on_hand) * p.std_cost) AS DECIMAL(14,0))     AS cost_to_reorder_point
FROM rpt.inventory_position AS ip
JOIN dbo.dim_product AS p ON p.part_id = ip.part_id
WHERE ip.snapshot_date = (SELECT MAX(snapshot_date) FROM rpt.inventory_position)
  AND ip.stock_status IN ('Out of stock', 'Below safety stock')
GROUP BY ip.stock_status;

/* 7. Top 10 out-of-stock positions by daily sales value */
SELECT TOP (10)
    pl.plant_code,
    p.part_number,
    p.family,
    a.abc_class,
    ip.safety_stock,
    ip.avg_daily_demand,
    CAST(ip.avg_daily_demand * p.list_price AS DECIMAL(12,0)) AS daily_sales_value
FROM rpt.inventory_position AS ip
JOIN dbo.dim_product AS p  ON p.part_id  = ip.part_id
JOIN dbo.dim_plant   AS pl ON pl.plant_id = ip.plant_id
JOIN rpt.abc_class   AS a  ON a.part_id  = ip.part_id
WHERE ip.snapshot_date = (SELECT MAX(snapshot_date) FROM rpt.inventory_position)
  AND ip.stock_status = 'Out of stock'
ORDER BY daily_sales_value DESC;

/* 8. How often does the same position run out? Months out of stock (of 12) per plant/part */
WITH months_out AS (
    SELECT
        plant_id,
        part_id,
        SUM(CASE WHEN stock_status = 'Out of stock' THEN 1 ELSE 0 END) AS months_out_of_stock
    FROM rpt.inventory_position
    GROUP BY plant_id, part_id
)
SELECT
    months_out_of_stock,
    COUNT(*) AS plant_parts
FROM months_out
GROUP BY months_out_of_stock
ORDER BY months_out_of_stock;

/* ---------------------------------------------------------------------------
   Overstock
--------------------------------------------------------------------------- */

/* 9. Excess by product family at the latest month end, and a yearly carrying cost
      at 20% of the excess value (storage, capital, handling, obsolescence) */
SELECT
    p.family,
    COUNT(*)                                          AS overstock_positions,
    CAST(SUM(ip.excess_value) AS DECIMAL(14,0))       AS excess_value,
    CAST(SUM(ip.excess_value) * 0.20 AS DECIMAL(14,0)) AS carrying_cost_per_year
FROM rpt.inventory_position AS ip
JOIN dbo.dim_product AS p ON p.part_id = ip.part_id
WHERE ip.snapshot_date = (SELECT MAX(snapshot_date) FROM rpt.inventory_position)
  AND ip.stock_status = 'Overstock'
GROUP BY p.family
ORDER BY excess_value DESC;

/* 10. Top 10 overstock positions, with days since the stock last moved */
SELECT TOP (10)
    pl.plant_code,
    p.part_number,
    p.family,
    ip.qty_on_hand,
    ip.target_stock,
    ip.days_of_supply,
    CAST(ip.excess_value AS DECIMAL(12,0))                        AS excess_value,
    DATEDIFF(DAY, s.last_movement_date, ip.snapshot_date)         AS days_since_last_movement
FROM rpt.inventory_position AS ip
JOIN dbo.dim_product AS p  ON p.part_id  = ip.part_id
JOIN dbo.dim_plant   AS pl ON pl.plant_id = ip.plant_id
LEFT JOIN dbo.fact_inventory_snapshot AS s
       ON s.snapshot_date = ip.snapshot_date
      AND s.plant_id      = ip.plant_id
      AND s.part_id       = ip.part_id
WHERE ip.snapshot_date = (SELECT MAX(snapshot_date) FROM rpt.inventory_position)
  AND ip.stock_status = 'Overstock'
ORDER BY ip.excess_value DESC;

/* 11. Stock age: days since last movement at the latest month end */
WITH aged AS (
    SELECT
        s.ext_cost,
        CASE
            WHEN DATEDIFF(DAY, s.last_movement_date, s.snapshot_date) <= 30  THEN '1. 0-30 days'
            WHEN DATEDIFF(DAY, s.last_movement_date, s.snapshot_date) <= 90  THEN '2. 31-90 days'
            WHEN DATEDIFF(DAY, s.last_movement_date, s.snapshot_date) <= 180 THEN '3. 91-180 days'
            ELSE '4. over 180 days'
        END AS age_band
    FROM dbo.fact_inventory_snapshot AS s
    WHERE s.snapshot_date = (SELECT MAX(snapshot_date) FROM rpt.inventory_position)
)
SELECT
    age_band,
    COUNT(*)                                                          AS positions,
    CAST(SUM(ext_cost) AS DECIMAL(14,0))                              AS inventory_value,
    CAST(SUM(ext_cost) * 100.0 / SUM(SUM(ext_cost)) OVER () AS DECIMAL(5,1)) AS pct_of_value
FROM aged
GROUP BY age_band
ORDER BY age_band;

/* 12. Rebalancing: parts that are overstocked at one plant and short at another.
       For each short position take the plant with the biggest surplus and move
       the smaller of (surplus above target) and (gap to safety stock). */
WITH latest AS (
    SELECT *
    FROM rpt.inventory_position
    WHERE snapshot_date = (SELECT MAX(snapshot_date) FROM rpt.inventory_position)
),
matches AS (
    SELECT
        short.plant_id                                   AS to_plant_id,
        short.part_id,
        short.stock_status,
        short.safety_stock - short.qty_on_hand           AS units_needed,
        surplus.plant_id                                 AS from_plant_id,
        surplus.qty_on_hand - surplus.target_stock       AS units_spare,
        ROW_NUMBER() OVER (PARTITION BY short.plant_id, short.part_id
                           ORDER BY surplus.qty_on_hand - surplus.target_stock DESC) AS pick
    FROM latest AS short
    JOIN latest AS surplus
      ON surplus.part_id      = short.part_id
     AND surplus.plant_id    <> short.plant_id
     AND surplus.stock_status = 'Overstock'
    WHERE short.stock_status IN ('Out of stock', 'Below safety stock')
)
SELECT
    COUNT(*)                                                               AS short_positions_fixable,
    SUM(CASE WHEN m.stock_status = 'Out of stock' THEN 1 ELSE 0 END)       AS of_which_out_of_stock,
    SUM(CASE WHEN m.units_spare >= m.units_needed THEN 1 ELSE 0 END)       AS fully_covered,
    SUM(CASE WHEN m.units_spare < m.units_needed THEN m.units_spare ELSE m.units_needed END) AS units_to_move,
    CAST(SUM(CASE WHEN m.units_spare < m.units_needed THEN m.units_spare ELSE m.units_needed END * p.std_cost)
         AS DECIMAL(14,0))                                                 AS value_to_move
FROM matches AS m
JOIN dbo.dim_product AS p ON p.part_id = m.part_id
WHERE m.pick = 1;

/* ---------------------------------------------------------------------------
   Turns, days on hand and delivery
--------------------------------------------------------------------------- */

/* 13. Inventory turns and days inventory outstanding (DIO) by family
       turns = COGS over the window / average month-end inventory value
       DIO   = 365 / turns */
WITH cogs AS (
    SELECT p.family, SUM(o.qty * o.unit_cost) AS cogs
    FROM dbo.fact_orders AS o
    JOIN dbo.dim_product AS p ON p.part_id = o.part_id
    CROSS JOIN dbo.report_settings AS rs
    WHERE o.order_date BETWEEN rs.window_start AND rs.window_end
    GROUP BY p.family
),
month_value AS (
    SELECT p.family, s.snapshot_date, SUM(s.ext_cost) AS inventory_value
    FROM dbo.fact_inventory_snapshot AS s
    JOIN dbo.dim_product AS p ON p.part_id = s.part_id
    CROSS JOIN dbo.report_settings AS rs
    WHERE s.snapshot_date BETWEEN rs.window_start AND rs.window_end
    GROUP BY p.family, s.snapshot_date
),
avg_value AS (
    SELECT family, AVG(inventory_value) AS avg_inventory
    FROM month_value
    GROUP BY family
)
SELECT
    c.family,
    CAST(c.cogs AS DECIMAL(14,0))                          AS cogs,
    CAST(a.avg_inventory AS DECIMAL(14,0))                 AS avg_inventory,
    CAST(c.cogs / a.avg_inventory AS DECIMAL(6,2))         AS turns,
    CAST(365 * a.avg_inventory / c.cogs AS DECIMAL(6,1))   AS dio_days
FROM cogs AS c
JOIN avg_value AS a ON a.family = c.family
ORDER BY dio_days DESC;
-- For the company total, drop the family grouping: 9.4 turns, 38.7 days.

/* 14. On-time delivery over the window (shipped order lines only) */
SELECT
    pl.plant_name,
    COUNT(*)                                                         AS shipped_lines,
    CAST(AVG(CAST(o.on_time AS DECIMAL(5,4))) * 100 AS DECIMAL(5,1)) AS on_time_pct,
    CAST(AVG(CASE WHEN o.on_time = 0 THEN DATEDIFF(DAY, o.promise_date, o.ship_date) * 1.0 END) AS DECIMAL(5,1)) AS avg_days_late
FROM dbo.fact_orders AS o
JOIN dbo.dim_plant AS pl ON pl.plant_id = o.plant_id
CROSS JOIN dbo.report_settings AS rs
WHERE o.order_date BETWEEN rs.window_start AND rs.window_end
  AND o.on_time IS NOT NULL
GROUP BY ROLLUP (pl.plant_name)
ORDER BY on_time_pct;

/* 15. Does a short position hurt delivery? Order lines matched to the stock
       status of their plant/part at the previous month end. */
SELECT
    ip.stock_status,
    COUNT(*)                                                         AS shipped_lines,
    CAST(AVG(CAST(o.on_time AS DECIMAL(5,4))) * 100 AS DECIMAL(5,1)) AS on_time_pct
FROM dbo.fact_orders AS o
JOIN rpt.inventory_position AS ip
  ON ip.snapshot_date = EOMONTH(o.order_date, -1)
 AND ip.plant_id      = o.plant_id
 AND ip.part_id       = o.part_id
WHERE o.on_time IS NOT NULL
GROUP BY ip.stock_status
ORDER BY on_time_pct;
GO
