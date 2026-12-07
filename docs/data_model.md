# Data model

The Power BI report uses a star schema: 4 fact tables around 5 dimension tables, with 13 relationships. Every relationship is many-to-one with a single filter direction, from the dimension to the fact. All measures are in a separate `Measures_table`.

![Model view in Power BI](../images/Relationship%20Model.png)

## Diagram

```mermaid
erDiagram
    dim_plant ||--o{ dim_line : "plant_id"
    dim_plant ||--o{ inventory_position : "plant_id"

    dim_date ||--o{ schedule_adherence : "date = week_start"
    dim_date ||--o{ production_hourly : "date"
    dim_date ||--o{ production_runs : "date = run_start_date"
    dim_date ||--o{ inventory_position : "date = snapshot_date"

    dim_line ||--o{ schedule_adherence : "line_id"
    dim_line ||--o{ production_hourly : "line_id"
    dim_line ||--o{ production_runs : "line_id"

    dim_product ||--o{ production_hourly : "part_id"
    dim_product ||--o{ production_runs : "part_id"
    dim_product ||--o{ inventory_position : "part_id"

    dim_downtime_reason ||--o{ production_hourly : "reason_id = downtime_reason_id"

    dim_plant {
        int plant_id PK
        string plant_code
        string plant_name
    }
    dim_line {
        int line_id PK
        int plant_id FK
        string line_code
        string product_family
        int ideal_rate_uph
    }
    dim_product {
        int part_id PK
        string part_number
        string family
        decimal std_cost
    }
    dim_date {
        date date PK
        date week_start
        string month_name
    }
    dim_downtime_reason {
        int reason_id PK
        string reason_code
        string category
    }
    schedule_adherence {
        date week_start FK
        int line_id FK
        int scheduled_units
        int produced_units
    }
    production_hourly {
        date date FK
        int line_id FK
        int part_id FK
        int downtime_reason_id FK
        int units_produced
        int downtime_minutes
    }
    production_runs {
        string run_id PK
        date run_start_date FK
        int line_id FK
        int part_id FK
        int production_hours
        int changeover_minutes
    }
    inventory_position {
        date snapshot_date FK
        int plant_id FK
        int part_id FK
        int qty_on_hand
        int safety_stock
        int target_stock
        string stock_status
    }
```

## Relationships

| # | From (many) | To (one) | Cardinality | Filter direction | Used by |
| --- | --- | --- | --- | --- | --- |
| 1 | `schedule_adherence[week_start]` | `dim_date[date]` | Many to one | Single | Month slicer on Performance to Schedule |
| 2 | `production_hourly[date]` | `dim_date[date]` | Many to one | Single | Month slicer on Run Efficiency |
| 3 | `production_runs[run_start_date]` | `dim_date[date]` | Many to one | Single | Month slicer on Run Efficiency |
| 4 | `inventory_position[snapshot_date]` | `dim_date[date]` | Many to one | Single | Monthly Stock Status chart |
| 5 | `schedule_adherence[line_id]` | `dim_line[line_id]` | Many to one | Single | Line ranking, heatmap |
| 6 | `production_hourly[line_id]` | `dim_line[line_id]` | Many to one | Single | Downtime by line and plant |
| 7 | `production_runs[line_id]` | `dim_line[line_id]` | Many to one | Single | Run rate by line, scatter |
| 8 | `dim_line[plant_id]` | `dim_plant[plant_id]` | Many to one | Single | Plant slicer for the production pages |
| 9 | `inventory_position[plant_id]` | `dim_plant[plant_id]` | Many to one | Single | Plant slicer on Inventory vs Target |
| 10 | `production_hourly[part_id]` | `dim_product[part_id]` | Many to one | Single | Ready for product filters (not on a page yet) |
| 11 | `production_runs[part_id]` | `dim_product[part_id]` | Many to one | Single | Ready for product filters (not on a page yet) |
| 12 | `inventory_position[part_id]` | `dim_product[part_id]` | Many to one | Single | Family slicer, part table |
| 13 | `production_hourly[downtime_reason_id]` | `dim_downtime_reason[reason_id]` | Many to one | Single | Downtime by Reason chart |

## Things worth knowing about the model

**The plant filter reaches the facts in two ways.** Production tables have no `plant_id`. They reach `dim_plant` through `dim_line` (relationship 8), so the plant slicer works on them as a snowflake. `inventory_position` is stored by plant, so it links to `dim_plant` directly (relationship 9). Both paths filter in one direction only, so there is no ambiguity.

**Grain is different in every fact table:**

| Fact table | One row per | Rows |
| --- | --- | ---: |
| `schedule_adherence` | line, week | 624 |
| `production_hourly` | line, operating hour | 58,248 |
| `production_runs` | run (same part on the same line without a break) | 10,425 |
| `inventory_position` | plant, part, month end | 4,800 |

**Dates join on different days.** Weekly schedule rows join on the Monday of the week, runs on the day the run started, and inventory rows on the month end. A month slicer puts a week in the month its Monday falls in.

**Stock is semi-additive.** You can add stock across plants and parts, but not across months. Every stock measure in `dax/measures.dax` filters to `MAX(snapshot_date)` in the current context, so a card shows the latest month end and the monthly chart shows each month end on its own.

**Not in the model:** `fact_orders` and `dim_customer` are used in SQL only, for demand, safety stock, ABC classes and on-time delivery. The demand results come into the model through `inventory_position` (`avg_daily_demand`, `safety_stock`, `target_stock`).
