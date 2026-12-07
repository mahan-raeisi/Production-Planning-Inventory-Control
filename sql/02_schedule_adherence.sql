/*
    PlantOPS - 02 Performance to schedule
    Question: did each line produce what was scheduled each week?
    Adherence % = produced units / scheduled units.
    Only full weeks inside the analysis window are used (the last week in the data has 1 day).
*/

USE PlantOPS;
GO

/* Weekly adherence by line, with plant and family */
CREATE OR ALTER VIEW rpt.schedule_adherence AS
SELECT
    s.week_start,
    s.line_id,
    l.line_code,
    l.plant_id,
    p.plant_name,
    l.product_family,
    s.scheduled_units,
    s.produced_units,
    s.produced_units - s.scheduled_units                                   AS units_variance,
    CAST(s.produced_units * 1.0 / NULLIF(s.scheduled_units, 0) AS DECIMAL(6,4)) AS adherence_pct
FROM dbo.fact_weekly_schedule AS s
JOIN dbo.dim_line  AS l ON l.line_id  = s.line_id
JOIN dbo.dim_plant AS p ON p.plant_id = l.plant_id
CROSS JOIN dbo.report_settings AS rs
WHERE s.week_start >= rs.window_start
  AND DATEADD(DAY, 6, s.week_start) <= rs.window_end;   -- full weeks only
GO

/* 1. Adherence by plant for the whole window */
SELECT
    plant_name,
    SUM(scheduled_units)                                              AS scheduled_units,
    SUM(produced_units)                                               AS produced_units,
    CAST(SUM(produced_units) * 100.0 / SUM(scheduled_units) AS DECIMAL(5,1)) AS adherence_pct
FROM rpt.schedule_adherence
GROUP BY plant_name
ORDER BY adherence_pct;

/* 2. Line ranking: worst adherence first, with how many weeks fell below 90% */
WITH line_totals AS (
    SELECT
        line_code,
        plant_name,
        product_family,
        SUM(scheduled_units)                                     AS scheduled_units,
        SUM(produced_units)                                      AS produced_units,
        SUM(CASE WHEN adherence_pct < 0.90 THEN 1 ELSE 0 END)    AS weeks_below_90,
        COUNT(*)                                                 AS weeks
    FROM rpt.schedule_adherence
    GROUP BY line_code, plant_name, product_family
)
SELECT
    RANK() OVER (ORDER BY produced_units * 1.0 / scheduled_units)            AS worst_rank,
    line_code,
    plant_name,
    product_family,
    CAST(produced_units * 100.0 / scheduled_units AS DECIMAL(5,1))           AS adherence_pct,
    produced_units - scheduled_units                                         AS units_variance,
    weeks_below_90,
    weeks
FROM line_totals
ORDER BY worst_rank;

/* 3. Monthly trend for the company */
SELECT
    DATEFROMPARTS(YEAR(week_start), MONTH(week_start), 1)                   AS month_start,
    CAST(SUM(produced_units) * 100.0 / SUM(scheduled_units) AS DECIMAL(5,1)) AS adherence_pct
FROM rpt.schedule_adherence
GROUP BY DATEFROMPARTS(YEAR(week_start), MONTH(week_start), 1)
ORDER BY month_start;
GO
