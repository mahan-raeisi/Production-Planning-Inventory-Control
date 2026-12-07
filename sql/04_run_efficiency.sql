/*
    PlantOPS - 04 Run efficiency
    A "run" is an unbroken stretch of production hours on one line making the same part.
    A changeover is the start of a new run: the part on the line differs from the previous production hour.
    Run rate % = units produced per production hour / the line's ideal units per hour.
    Changeover minutes = downtime logged as reason CHG (Changeover / setup) during the run.
    Note: every line makes only one product family, so there are no family-to-family transitions.
*/

USE PlantOPS;
GO

/* One row per run */
CREATE OR ALTER VIEW rpt.production_runs AS
WITH ordered AS (
    SELECT
        h.*,
        ROW_NUMBER() OVER (PARTITION BY h.line_id ORDER BY h.[date], h.[hour])                AS rn_line,
        ROW_NUMBER() OVER (PARTITION BY h.line_id, h.part_id ORDER BY h.[date], h.[hour])     AS rn_line_part
    FROM dbo.fact_production_hourly AS h
),
grouped AS (
    /* gaps and islands: the difference stays constant while the same part keeps running */
    SELECT *, rn_line - rn_line_part AS run_group
    FROM ordered
),
runs AS (
    SELECT
        line_id,
        part_id,
        run_group,
        MIN(DATEADD(HOUR, [hour], CAST([date] AS DATETIME2(0))))  AS run_start,
        MAX(DATEADD(HOUR, [hour], CAST([date] AS DATETIME2(0))))  AS run_end_hour,
        MIN(rn_line)                                              AS first_rn,
        COUNT(*)                                                  AS production_hours,
        SUM(units_produced)                                       AS units_produced,
        SUM(scrap_units)                                          AS scrap_units,
        SUM(downtime_minutes)                                     AS downtime_minutes,
        SUM(CASE WHEN downtime_reason_id = 1 THEN downtime_minutes ELSE 0 END) AS changeover_minutes
    FROM grouped
    GROUP BY line_id, part_id, run_group
),
with_previous AS (
    SELECT
        r.*,
        LAG(r.part_id) OVER (PARTITION BY r.line_id ORDER BY r.first_rn) AS previous_part_id
    FROM runs AS r
)
SELECT
    CONCAT(l.line_code, '-', FORMAT(w.run_start, 'yyyyMMddHH'))          AS run_id,
    w.line_id,
    w.part_id,
    w.previous_part_id,
    CASE WHEN w.previous_part_id IS NULL THEN 0 ELSE 1 END               AS is_changeover,
    w.run_start,
    CAST(w.run_start AS DATE)                                            AS run_start_date,
    w.production_hours,
    w.units_produced,
    w.scrap_units,
    w.downtime_minutes,
    w.changeover_minutes,
    l.ideal_rate_uph,
    CAST(w.units_produced * 1.0 / w.production_hours AS DECIMAL(10,2))  AS actual_rate_uph,
    CAST(w.units_produced * 1.0 / (w.production_hours * l.ideal_rate_uph) AS DECIMAL(6,4)) AS run_rate_pct,
    CASE
        WHEN w.production_hours <= 2  THEN '1-2 h'
        WHEN w.production_hours <= 4  THEN '3-4 h'
        WHEN w.production_hours <= 8  THEN '5-8 h'
        WHEN w.production_hours <= 16 THEN '9-16 h'
        ELSE '17+ h'
    END                                                                  AS run_length_band
FROM with_previous AS w
JOIN dbo.dim_line AS l ON l.line_id = w.line_id
CROSS JOIN dbo.report_settings AS rs
WHERE CAST(w.run_start AS DATE) BETWEEN rs.window_start AND rs.window_end;
GO

/* 1. Efficiency by line */
SELECT
    l.line_code,
    l.product_family,
    COUNT(*)                                                                       AS runs,
    SUM(r.is_changeover)                                                           AS changeovers,
    CAST(AVG(r.production_hours * 1.0) AS DECIMAL(6,1))                            AS avg_run_hours,
    CAST(SUM(r.units_produced) * 100.0 / SUM(r.production_hours * r.ideal_rate_uph) AS DECIMAL(5,1)) AS run_rate_pct,
    SUM(r.changeover_minutes) / 60                                                  AS changeover_hours
FROM rpt.production_runs AS r
JOIN dbo.dim_line AS l ON l.line_id = r.line_id
GROUP BY l.line_code, l.product_family
ORDER BY run_rate_pct;

/* 2. Does run length affect throughput? */
SELECT
    run_length_band,
    COUNT(*)                                                                       AS runs,
    CAST(SUM(units_produced) * 100.0 / SUM(production_hours * ideal_rate_uph) AS DECIMAL(5,1)) AS run_rate_pct,
    CAST(AVG(changeover_minutes * 1.0) AS DECIMAL(6,1))                            AS avg_changeover_minutes
FROM rpt.production_runs
GROUP BY run_length_band
ORDER BY MIN(production_hours);

/* 3. Downtime by reason in the window */
SELECT
    dr.reason_description,
    dr.category,
    SUM(h.downtime_minutes) / 60                                                   AS downtime_hours,
    CAST(SUM(h.downtime_minutes) * 100.0 / SUM(SUM(h.downtime_minutes)) OVER () AS DECIMAL(5,1)) AS pct_of_downtime
FROM dbo.fact_production_hourly AS h
JOIN dbo.dim_downtime_reason AS dr ON dr.reason_id = h.downtime_reason_id
CROSS JOIN dbo.report_settings AS rs
WHERE h.[date] BETWEEN rs.window_start AND rs.window_end
GROUP BY dr.reason_description, dr.category
ORDER BY downtime_hours DESC;
GO
