/*
    PlantOPS - 01 Load the CSV files
    Before running: set @DataFolder to the folder that holds the 10 raw CSV files.
    The SQL Server service account needs read access to that folder.
*/

USE PlantOPS;
GO

DECLARE @DataFolder NVARCHAR(400) = N'C:\Projects\PlantOPS\Data\raw\';   -- <-- change this path

IF RIGHT(@DataFolder, 1) <> N'\' SET @DataFolder += N'\';

/* Load order: dimensions first, then facts (foreign keys) */
DECLARE @tables TABLE (load_order INT, table_name SYSNAME);
INSERT INTO @tables VALUES
    (1, 'dim_date'), (2, 'dim_plant'), (3, 'dim_line'), (4, 'dim_product'),
    (5, 'dim_customer'), (6, 'dim_downtime_reason'),
    (7, 'fact_weekly_schedule'), (8, 'fact_production_hourly'),
    (9, 'fact_orders'), (10, 'fact_inventory_snapshot');

/* Empty the tables, facts first */
DELETE FROM dbo.fact_inventory_snapshot;
DELETE FROM dbo.fact_orders;
DELETE FROM dbo.fact_production_hourly;
DELETE FROM dbo.fact_weekly_schedule;
DELETE FROM dbo.dim_line;
DELETE FROM dbo.dim_plant;
DELETE FROM dbo.dim_product;
DELETE FROM dbo.dim_customer;
DELETE FROM dbo.dim_downtime_reason;
DELETE FROM dbo.dim_date;

DECLARE @name SYSNAME, @sql NVARCHAR(MAX);
DECLARE load_cursor CURSOR LOCAL FAST_FORWARD FOR
    SELECT table_name FROM @tables ORDER BY load_order;

OPEN load_cursor;
FETCH NEXT FROM load_cursor INTO @name;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @sql = N'BULK INSERT dbo.' + QUOTENAME(@name) +
               N' FROM ''' + @DataFolder + @name + N'.csv''' +
               N' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDTERMINATOR = '','', ROWTERMINATOR = ''0x0d0a'', KEEPNULLS, TABLOCK);';
    EXEC sp_executesql @sql;
    FETCH NEXT FROM load_cursor INTO @name;
END
CLOSE load_cursor;
DEALLOCATE load_cursor;
GO

/* Row count check: expected counts are from the dataset download page */
SELECT t.table_name, t.expected_rows, c.loaded_rows,
       CASE WHEN t.expected_rows = c.loaded_rows THEN 'OK' ELSE 'CHECK' END AS result
FROM (VALUES
        ('dim_date', 974), ('dim_plant', 3), ('dim_line', 12), ('dim_product', 200),
        ('dim_customer', 80), ('dim_downtime_reason', 10), ('fact_weekly_schedule', 1680),
        ('fact_production_hourly', 155340), ('fact_orders', 44848), ('fact_inventory_snapshot', 9575)
     ) AS t (table_name, expected_rows)
JOIN (
        SELECT 'dim_date' AS table_name, COUNT(*) AS loaded_rows FROM dbo.dim_date
        UNION ALL SELECT 'dim_plant', COUNT(*) FROM dbo.dim_plant
        UNION ALL SELECT 'dim_line', COUNT(*) FROM dbo.dim_line
        UNION ALL SELECT 'dim_product', COUNT(*) FROM dbo.dim_product
        UNION ALL SELECT 'dim_customer', COUNT(*) FROM dbo.dim_customer
        UNION ALL SELECT 'dim_downtime_reason', COUNT(*) FROM dbo.dim_downtime_reason
        UNION ALL SELECT 'fact_weekly_schedule', COUNT(*) FROM dbo.fact_weekly_schedule
        UNION ALL SELECT 'fact_production_hourly', COUNT(*) FROM dbo.fact_production_hourly
        UNION ALL SELECT 'fact_orders', COUNT(*) FROM dbo.fact_orders
        UNION ALL SELECT 'fact_inventory_snapshot', COUNT(*) FROM dbo.fact_inventory_snapshot
     ) AS c ON c.table_name = t.table_name
ORDER BY t.table_name;
GO
