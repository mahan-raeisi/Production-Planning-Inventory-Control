# Data dictionary

Two layers of data:

- `data/raw`: the 10 source files exactly as downloaded from the [PlantOPS demo data page](https://plantopsbi.com/demo-data/). January 2024 to August 2026.
- `data/derived`: the 9 tables the Power BI report loads. They are exported from the SQL views in `sql/02` to `sql/04` and cover the 12-month analysis window, September 2025 to August 2026.

## Raw tables

| File | Rows | One row per | Key columns |
| --- | ---: | --- | --- |
| `dim_date.csv` | 974 | day | `date` |
| `dim_plant.csv` | 3 | plant | `plant_id` |
| `dim_line.csv` | 12 | production line | `line_id`, `plant_id` |
| `dim_product.csv` | 200 | part | `part_id` |
| `dim_customer.csv` | 80 | customer | `customer_id` |
| `dim_downtime_reason.csv` | 10 | downtime reason | `reason_id` |
| `fact_weekly_schedule.csv` | 1,680 | line, week | `week_start`, `line_id` |
| `fact_production_hourly.csv` | 155,340 | line, operating hour | `date`, `hour`, `line_id` |
| `fact_orders.csv` | 44,848 | sales order line | `order_no`, `line_no` |
| `fact_inventory_snapshot.csv` | 9,575 | plant, part, month end | `snapshot_date`, `plant_id`, `part_id` |

Three more files on the site (labor, plant P&L, safety incidents) are not used here.

## Derived tables (Power BI model)

The `dim_` files in `data/derived` have the same columns as the raw ones. `dim_date` only covers the analysis window.

### schedule_adherence
One row per line per full week (52 weeks × 12 lines).

| Column | Meaning |
| --- | --- |
| `week_start` | Monday of the week |
| `line_id` | Production line |
| `scheduled_units` | Units the plan asked for |
| `produced_units` | Units actually made |
| `units_variance` | produced − scheduled (negative = behind plan) |
| `adherence_pct` | produced ÷ scheduled |

### production_hourly
The raw hourly table filtered to the analysis window. Same columns as `fact_production_hourly`.

| Column | Meaning |
| --- | --- |
| `units_produced`, `units_target` | Output in the hour and the hour's target (the line's ideal rate) |
| `scrap_units` | Units scrapped |
| `downtime_minutes` | Minutes stopped in the hour |
| `downtime_reason_id` | Why it stopped. Empty when `downtime_minutes` is 0 |

### production_runs
One row per run: an unbroken stretch of hours on one line making the same part. Built in `sql/04_run_efficiency.sql`.

| Column | Meaning |
| --- | --- |
| `run_id` | Line code + start hour, e.g. `PDX-01-2025090106` |
| `part_id`, `previous_part_id` | Part made in this run and in the run before it |
| `is_changeover` | 1 when the run started with a part change |
| `run_start`, `run_start_date` | When the run started |
| `production_hours` | Length of the run in hours |
| `units_produced`, `scrap_units`, `downtime_minutes` | Totals for the run |
| `changeover_minutes` | Downtime coded `CHG` (Changeover / setup) during the run |
| `ideal_rate_uph` | Line's ideal units per hour |
| `actual_rate_uph` | units_produced ÷ production_hours |
| `run_rate_pct` | actual_rate_uph ÷ ideal_rate_uph |
| `run_length_band` | Run length group: 3-4 h, 5-8 h, 9-16 h |

### inventory_position
One row per plant, part and month end: the 400 plant/part pairs that had orders in the window × 12 month ends = 4,800 rows. Built in `sql/03_inventory_targets.sql`.

| Column | Meaning |
| --- | --- |
| `snapshot_date` | Month end |
| `qty_on_hand` | Units in stock. 0 when the snapshot has no row for the pair |
| `inventory_value` | Stock value at the snapshot unit cost |
| `avg_daily_demand` | Units ordered per day over the window |
| `safety_stock` | 1.645 × daily demand std dev × √14 |
| `reorder_point` | daily demand × 14 + safety stock |
| `target_stock` | reorder point + daily demand × 30 |
| `days_of_supply` | qty_on_hand ÷ avg_daily_demand |
| `stock_status` | Out of stock, Below safety stock, Within target, or Overstock |
| `excess_value` | Value of the units above target stock |

The 1.645, 14 and 30 are the service level (95%), the replenishment lead time in days and the review period in days. They are stored in `dbo.report_settings` and can be changed and rerun.
