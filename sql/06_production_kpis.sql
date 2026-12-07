/*
    PlantOPS - 06 Production planning KPIs
    The numbers behind the production section of report/analytical_report.md.
    Run after 02_schedule_adherence.sql and 04_run_efficiency.sql.

    OEE here is calculated per operating hour in the hourly table:
        availability = (operating minutes - downtime minutes) / operating minutes
        performance  = units produced / (run minutes / 60 x ideal units per hour)
        quality      = 1 - scrap units / units produced
        OEE          = availability x performance x quality
*/

USE PlantOPS;
GO

/* 1. Schedule adherence: company totals over the 52 full weeks */
SELECT
    SUM(scheduled_units)                                                          AS scheduled_units,
    SUM(produced_units)                                                           AS produced_units,
    SUM(produced_units) - SUM(scheduled_units)                                    AS units_short,
    CAST(SUM(produced_units) * 100.0 / SUM(scheduled_units) AS DECIMAL(5,1))      AS adherence_pct,
    COUNT(*)                                                                      AS line_weeks,
    SUM(CASE WHEN produced_units * 1.0 / scheduled_units <  0.80 THEN 1 ELSE 0 END) AS weeks_below_80,
    SUM(CASE WHEN produced_units * 1.0 / scheduled_units <  0.90 THEN 1 ELSE 0 END) AS weeks_below_90,
    SUM(CASE WHEN produced_units * 1.0 / scheduled_units >= 0.95 THEN 1 ELSE 0 END) AS weeks_at_95_plus
FROM rpt.schedule_adherence;

/* 2. OEE by line, worst first */
WITH line_hours AS (
    SELECT
        l.line_code,
        l.product_family,
        COUNT(*) * 60.0                                                AS operating_minutes,
        SUM(h.downtime_minutes)                                        AS downtime_minutes,
        SUM(h.units_produced)                                          AS units_produced,
        SUM(h.scrap_units)                                             AS scrap_units,
        SUM(l.ideal_rate_uph * (60 - h.downtime_minutes) / 60.0)       AS ideal_units_in_run_time
    FROM dbo.fact_production_hourly AS h
    JOIN dbo.dim_line AS l ON l.line_id = h.line_id
    CROSS JOIN dbo.report_settings AS rs
    WHERE h.[date] BETWEEN rs.window_start AND rs.window_end
    GROUP BY l.line_code, l.product_family
),
factors AS (
    SELECT
        line_code,
        product_family,
        (operating_minutes - downtime_minutes) / operating_minutes   AS availability,
        units_produced / ideal_units_in_run_time                     AS performance,
        1 - scrap_units * 1.0 / units_produced                       AS quality
    FROM line_hours
)
SELECT
    line_code,
    product_family,
    CAST(availability * 100 AS DECIMAL(5,1))                          AS availability_pct,
    CAST(performance * 100 AS DECIMAL(5,1))                           AS performance_pct,
    CAST(quality * 100 AS DECIMAL(5,1))                               AS quality_pct,
    CAST(availability * performance * quality * 100 AS DECIMAL(5,1))  AS oee_pct
FROM factors
ORDER BY oee_pct;

/* 3. Downtime split: planned vs unplanned */
SELECT
    dr.category,
    SUM(h.downtime_minutes) / 60                                                       AS downtime_hours,
    CAST(SUM(h.downtime_minutes) * 100.0 / SUM(SUM(h.downtime_minutes)) OVER () AS DECIMAL(5,1)) AS pct_of_downtime
FROM dbo.fact_production_hourly AS h
JOIN dbo.dim_downtime_reason AS dr ON dr.reason_id = h.downtime_reason_id
CROSS JOIN dbo.report_settings AS rs
WHERE h.[date] BETWEEN rs.window_start AND rs.window_end
GROUP BY dr.category;

/* 4. Capacity lost to changeovers by line:
      changeover hours x ideal units per hour = units the line could have made */
SELECT
    l.line_code,
    l.product_family,
    COUNT(*)                                                     AS runs,
    CAST(AVG(r.production_hours * 1.0) AS DECIMAL(5,2))          AS avg_run_hours,
    CAST(SUM(r.changeover_minutes) / 60.0 AS DECIMAL(8,0))                     AS changeover_hours,
    CAST(SUM(r.changeover_minutes) / 60.0 * l.ideal_rate_uph AS DECIMAL(12,0)) AS units_lost
FROM rpt.production_runs AS r
JOIN dbo.dim_line AS l ON l.line_id = r.line_id
GROUP BY l.line_code, l.product_family, l.ideal_rate_uph
ORDER BY changeover_hours DESC;

/* 5. Changeovers that logged setup time, and how long they took */
SELECT
    COUNT(*)                                                                      AS changeovers,
    SUM(CASE WHEN changeover_minutes > 0 THEN 1 ELSE 0 END)                       AS with_setup_logged,
    CAST(AVG(CASE WHEN changeover_minutes > 0 THEN changeover_minutes * 1.0 END) AS DECIMAL(5,1)) AS avg_setup_minutes
FROM rpt.production_runs
WHERE is_changeover = 1;

/* 6. Good units made vs units ordered, by family.
      The order file and the production file were generated separately, so the
      ratio is a direction, not a balance. Panel Assemblies is the only family
      where production is below orders. */
WITH ordered AS (
    SELECT p.family, SUM(o.qty) AS units_ordered
    FROM dbo.fact_orders AS o
    JOIN dbo.dim_product AS p ON p.part_id = o.part_id
    CROSS JOIN dbo.report_settings AS rs
    WHERE o.order_date BETWEEN rs.window_start AND rs.window_end
    GROUP BY p.family
),
made AS (
    SELECT p.family, SUM(h.units_produced - h.scrap_units) AS good_units
    FROM dbo.fact_production_hourly AS h
    JOIN dbo.dim_product AS p ON p.part_id = h.part_id
    CROSS JOIN dbo.report_settings AS rs
    WHERE h.[date] BETWEEN rs.window_start AND rs.window_end
    GROUP BY p.family
)
SELECT
    o.family,
    o.units_ordered,
    m.good_units,
    CAST(m.good_units * 100.0 / o.units_ordered AS DECIMAL(7,1)) AS made_vs_ordered_pct
FROM ordered AS o
JOIN made AS m ON m.family = o.family
ORDER BY made_vs_ordered_pct;
GO
