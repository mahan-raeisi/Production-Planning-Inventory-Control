/*
    PlantOPS - 00 Create database, tables and report settings
    Run this first. It is safe to run again: it drops and recreates the tables.
*/

IF DB_ID('PlantOPS') IS NULL
    CREATE DATABASE PlantOPS;
GO

USE PlantOPS;
GO

IF SCHEMA_ID('rpt') IS NULL
    EXEC('CREATE SCHEMA rpt');
GO

/* ---------- Drop in reverse dependency order ---------- */
DROP TABLE IF EXISTS dbo.fact_inventory_snapshot;
DROP TABLE IF EXISTS dbo.fact_orders;
DROP TABLE IF EXISTS dbo.fact_production_hourly;
DROP TABLE IF EXISTS dbo.fact_weekly_schedule;
DROP TABLE IF EXISTS dbo.dim_line;
DROP TABLE IF EXISTS dbo.dim_plant;
DROP TABLE IF EXISTS dbo.dim_product;
DROP TABLE IF EXISTS dbo.dim_customer;
DROP TABLE IF EXISTS dbo.dim_downtime_reason;
DROP TABLE IF EXISTS dbo.dim_date;
DROP TABLE IF EXISTS dbo.report_settings;
GO

/* ---------- Report settings: change the analysis window and stock assumptions here ---------- */
CREATE TABLE dbo.report_settings (
    window_start        DATE          NOT NULL,  -- first day of the analysis window
    window_end          DATE          NOT NULL,  -- last day of the analysis window
    service_level       DECIMAL(5,3)  NOT NULL,  -- target chance of not running out during lead time
    z_score             DECIMAL(6,3)  NOT NULL,  -- z value for the service level (95% = 1.645)
    lead_time_days      INT           NOT NULL,  -- days from reorder to stock arriving
    review_period_days  INT           NOT NULL   -- days of cycle stock held above the reorder point
);

INSERT INTO dbo.report_settings
VALUES ('2025-09-01', '2026-08-31', 0.950, 1.645, 14, 30);
GO

/* ---------- Dimensions ---------- */
CREATE TABLE dbo.dim_date (
    [date]       DATE        NOT NULL PRIMARY KEY,
    [year]       INT         NOT NULL,
    month_num    INT         NOT NULL,
    month_name   VARCHAR(3)  NOT NULL,
    [quarter]    INT         NOT NULL,
    iso_week     INT         NOT NULL,
    week_start   DATE        NOT NULL,
    day_name     VARCHAR(9)  NOT NULL,
    is_weekday   BIT         NOT NULL
);

CREATE TABLE dbo.dim_plant (
    plant_id        INT          NOT NULL PRIMARY KEY,
    plant_code      VARCHAR(10)  NOT NULL,
    plant_name      VARCHAR(50)  NOT NULL,
    city            VARCHAR(50)  NOT NULL,
    [state]         CHAR(2)      NOT NULL,
    square_feet     INT          NOT NULL,
    base_headcount  INT          NOT NULL
);

CREATE TABLE dbo.dim_line (
    line_id         INT          NOT NULL PRIMARY KEY,
    plant_id        INT          NOT NULL REFERENCES dbo.dim_plant (plant_id),
    line_code       VARCHAR(10)  NOT NULL,
    line_name       VARCHAR(50)  NOT NULL,
    product_family  VARCHAR(50)  NOT NULL,
    shift_count     INT          NOT NULL,
    ideal_rate_uph  INT          NOT NULL   -- ideal units per hour
);

CREATE TABLE dbo.dim_product (
    part_id      INT            NOT NULL PRIMARY KEY,
    part_number  VARCHAR(20)    NOT NULL,
    part_name    VARCHAR(100)   NOT NULL,
    family       VARCHAR(50)    NOT NULL,
    std_cost     DECIMAL(12,2)  NOT NULL,
    list_price   DECIMAL(12,2)  NOT NULL,
    uom          VARCHAR(5)     NOT NULL,
    intro_date   DATE           NOT NULL
);

CREATE TABLE dbo.dim_customer (
    customer_id    INT          NOT NULL PRIMARY KEY,
    customer_code  VARCHAR(10)  NOT NULL,
    customer_name  VARCHAR(100) NOT NULL,
    segment        VARCHAR(50)  NOT NULL,
    [state]        CHAR(2)      NOT NULL
);

CREATE TABLE dbo.dim_downtime_reason (
    reason_id           INT          NOT NULL PRIMARY KEY,
    reason_code         VARCHAR(10)  NOT NULL,
    reason_description  VARCHAR(100) NOT NULL,
    category            VARCHAR(20)  NOT NULL   -- Planned / Unplanned
);

/* ---------- Facts ---------- */
CREATE TABLE dbo.fact_weekly_schedule (
    week_start       DATE  NOT NULL,
    line_id          INT   NOT NULL REFERENCES dbo.dim_line (line_id),
    scheduled_units  INT   NOT NULL,
    produced_units   INT   NOT NULL,
    CONSTRAINT PK_fact_weekly_schedule PRIMARY KEY (week_start, line_id)
);

CREATE TABLE dbo.fact_production_hourly (
    [date]              DATE  NOT NULL,
    [hour]              INT   NOT NULL,
    shift_no            INT   NOT NULL,
    line_id             INT   NOT NULL REFERENCES dbo.dim_line (line_id),
    part_id             INT   NOT NULL REFERENCES dbo.dim_product (part_id),
    units_produced      INT   NOT NULL,
    units_target        INT   NOT NULL,
    scrap_units         INT   NOT NULL,
    downtime_minutes    INT   NOT NULL,
    downtime_reason_id  INT   NULL REFERENCES dbo.dim_downtime_reason (reason_id),  -- empty when there was no downtime
    CONSTRAINT PK_fact_production_hourly PRIMARY KEY ([date], [hour], line_id)
);

CREATE TABLE dbo.fact_orders (
    order_no      VARCHAR(20)    NOT NULL,
    line_no       INT            NOT NULL,
    order_date    DATE           NOT NULL,
    customer_id   INT            NOT NULL REFERENCES dbo.dim_customer (customer_id),
    part_id       INT            NOT NULL REFERENCES dbo.dim_product (part_id),
    plant_id      INT            NOT NULL REFERENCES dbo.dim_plant (plant_id),
    qty           INT            NOT NULL,
    unit_price    DECIMAL(12,2)  NOT NULL,
    unit_cost     DECIMAL(12,2)  NOT NULL,
    promise_date  DATE           NOT NULL,
    ship_date     DATE           NULL,   -- empty for orders not yet shipped
    on_time       BIT            NULL,   -- empty for orders not yet shipped
    CONSTRAINT PK_fact_orders PRIMARY KEY (order_no, line_no)
);

CREATE TABLE dbo.fact_inventory_snapshot (
    snapshot_date       DATE           NOT NULL,   -- month end
    plant_id            INT            NOT NULL REFERENCES dbo.dim_plant (plant_id),
    part_id             INT            NOT NULL REFERENCES dbo.dim_product (part_id),
    qty_on_hand         INT            NOT NULL,
    unit_cost           DECIMAL(12,2)  NOT NULL,
    ext_cost            DECIMAL(14,2)  NOT NULL,
    last_movement_date  DATE           NOT NULL,
    CONSTRAINT PK_fact_inventory_snapshot PRIMARY KEY (snapshot_date, plant_id, part_id)
);
GO
