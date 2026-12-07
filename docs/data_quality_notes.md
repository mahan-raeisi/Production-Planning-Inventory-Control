# Data quality notes

Source: [PlantOPS demo data](https://plantopsbi.com/demo-data/), fictional company Cascadia Industrial Products. Downloaded 2026-12-04.

## Files and row counts

All 10 files loaded with the row counts listed on the download page.

| File | Rows | Date range |
| --- | ---: | --- |
| dim_date | 974 | 2024-01-01 to 2026-08-31 |
| dim_plant | 3 | |
| dim_line | 12 | |
| dim_product | 200 | |
| dim_customer | 80 | |
| dim_downtime_reason | 10 | |
| fact_weekly_schedule | 1,680 | weeks 2024-01-01 to 2026-08-31 |
| fact_production_hourly | 155,340 | 2024-01-01 to 2026-08-31 |
| fact_orders | 44,848 | 2024-01-01 to 2026-08-31 |
| fact_inventory_snapshot | 9,575 | month ends 2024-01-31 to 2026-08-31 |

## Checks

| Check | Result |
| --- | --- |
| Duplicate keys (orders, hourly production, schedule, snapshots) | None |
| Fact rows with no matching dimension row | None |
| Negative quantities or stock | None |
| `fact_orders.ship_date` and `on_time` empty | 605 rows: orders not shipped yet. Kept. |
| `fact_production_hourly.downtime_reason_id` empty | 107,729 rows, all with 0 downtime minutes. Expected. |
| Hours with downtime but no reason | None |
| Weekly schedule `produced_units` vs sum of hourly production | Match |
| Line endings | Windows (CRLF). The load script uses `0x0d0a`. |

## Decisions

- **Analysis window:** the most recent 12 months, 2025-09-01 to 2026-08-31. Set in `dbo.report_settings`.
- **Partial week:** the week starting 2026-08-31 has only one day of data, so weekly schedule analysis uses the 52 full weeks from 2025-09-01 to 2026-08-24.
- **Missing inventory rows:** a plant and part pair that has orders but no snapshot row in a month is treated as 0 on hand (out of stock). About 100 of the 400 pairs are missing each month.
- **Stocking location:** there are no warehouses in the data, so each plant is the stocking location, and demand is taken from `fact_orders.plant_id`.
- **Safety stock and targets:** not in the data. Calculated from daily order demand with a 95% service level (z = 1.645), a 14-day lead time and a 30-day review period. See `sql/03_inventory_targets.sql`.
- **Product families:** each line makes only one product family, so there are no family-to-family changeovers. Changeovers are part-to-part.
- **Changeover time:** taken from downtime coded `CHG` (Changeover / setup).
- **Not used:** labor, P&L and safety incident files.
