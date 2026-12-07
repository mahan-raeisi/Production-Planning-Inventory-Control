# PlantOPS: Production Planning & Inventory Control

**Two thirds of the stock positions are short, while 69% of the inventory money sits in 59 overstocked ones.** This project looks at a three-plant manufacturer from a central planner's seat: are the lines making what was scheduled, is finished-goods stock where it should be, and where does production time go?

**Tools:** SQL Server (T-SQL) · Power BI (Power Query, DAX, data modelling) · Deneb custom visual

**Full report:** [report/analytical_report.md](report/analytical_report.md)

---

## Business questions

1. **Performance to schedule:** does each line produce what was planned each week?
2. **Inventory vs target:** which parts are about to run out, which are overstocked, and how much cash is tied up?
3. **Run efficiency:** how close do lines run to their ideal speed, and how much time do changeovers and downtime cost?

## Key numbers (Sep 2025 to Aug 2026)

| | |
| --- | ---: |
| Schedule adherence | **87.5%** (1.15M units short) |
| Line-weeks below 90% adherence | 406 of 624 |
| OEE | **66.4%** (availability 87.1% · performance 77.6% · quality 98.3%) |
| Positions out of stock / below safety stock | 103 / 161 of 400 |
| Overstocked positions | 59 |
| Inventory value / value above target | $6.92M / **$3.13M** |
| Carrying cost of the excess (20% a year) | ~$626K |
| Inventory turns / days on hand | 9.4 / 38.7 days |
| On-time delivery | 94.6% |
| Downtime | 7,530 h (12.9% of operating time), 69% unplanned |

## Dashboard

### Performance to Schedule
![Performance to Schedule](images/Plantops%20%20Project_001.jpg)

### Inventory vs Target
![Inventory vs Target](images/Plantops%20%20Project_002.jpg)

### Run Efficiency
![Run Efficiency](images/Plantops%20%20Project_003.jpg)

A PDF export of all three pages is in [powerbi/Plantops  Project.pdf](powerbi/Plantops%20%20Project.pdf).

## Main findings

**1. The stock level is about right. The mix is wrong.**
Total stock is $6.9M against a policy average of about $7.5M. But 59 overstocked positions hold $4.8M of it, and the other 341 share $2.1M, so 66% of all positions are short. Panel Assemblies hold 70% of the excess. One part (CIP-PNL-0032 at Portland) has 749 days of supply.

**2. A items are not protected.**
57 A parts make up 80% of cost of goods sold. They are out of stock 25% of the time, the same as C parts, and they also hold 82% of the excess value.

**3. Some shortages can be fixed without making anything.**
48 short positions can be refilled from overstock at another plant: 5,431 units worth $224K, which clears 25 stock-outs.

**4. The schedule asks for more than the lines can do.**
Every line lands between 86.2% and 88.8% adherence. Lines run at 67.6% of ideal rate, but schedules are loaded at roughly 77%. That points to the plan, not a single weak line.

**5. Speed, not stoppages, is the biggest loss.**
Availability is flat at 86% to 88% on every line, while performance ranges from 65% to 86%. The two Panel Assembly lines are in the bottom three for OEE and have the highest scrap (5.2%), and Panel Assemblies are 62% of COGS.

**6. Changeovers cost about 283K units a year.**
That is around a quarter of the schedule shortfall. Setup time is logged on only 28% of changeovers, so the real figure is likely higher.

Recommendations with their size are in [section 3 of the report](report/analytical_report.md#3-recommendations).

---

## Data model

Star schema with 4 fact tables, 5 dimensions and 13 one-to-many relationships, all filtering one way from the dimension to the fact.

![Power BI model view](images/Relationship%20Model.png)

```mermaid
flowchart LR
    plant[dim_plant] --> line[dim_line]
    plant --> inv[inventory_position]
    date[dim_date] --> sched[schedule_adherence]
    date --> hourly[production_hourly]
    date --> runs[production_runs]
    date --> inv
    line --> sched
    line --> hourly
    line --> runs
    product[dim_product] --> hourly
    product --> runs
    product --> inv
    reason[dim_downtime_reason] --> hourly
```

| Fact table | Grain | Joins to |
| --- | --- | --- |
| `schedule_adherence` | line × week | dim_date (week_start), dim_line |
| `production_hourly` | line × operating hour | dim_date, dim_line, dim_product, dim_downtime_reason |
| `production_runs` | one run of the same part on one line | dim_date (run_start_date), dim_line, dim_product |
| `inventory_position` | plant × part × month end | dim_date (snapshot_date), dim_plant, dim_product |

Production tables reach `dim_plant` through `dim_line`, while inventory links to `dim_plant` directly. Stock is semi-additive, so every stock measure looks at the latest month end in the filter. Full relationship list and notes: [docs/data_model.md](docs/data_model.md).

## How it was built

| Step | Tool | File |
| --- | --- | --- |
| Create tables, load the 10 CSVs, check row counts | SQL Server | `sql/00_create_tables.sql`, `sql/01_load_data.sql` |
| Weekly schedule adherence and line ranking | SQL Server | `sql/02_schedule_adherence.sql` |
| Safety stock, reorder point, target stock, stock status | SQL Server | `sql/03_inventory_targets.sql` |
| Production runs and changeovers (gaps and islands) | SQL Server | `sql/04_run_efficiency.sql` |
| ABC, shortage, overstock, stock age, rebalancing, turns, on-time delivery | SQL Server | `sql/05_inventory_control.sql` |
| OEE, downtime split, changeover capacity loss | SQL Server | `sql/06_production_kpis.sql` |
| Model, measures, report | Power BI, DAX | `powerbi/Plantops Project.pbix`, `dax/` |

**Safety stock and targets.** The source data has no stock targets, so they are calculated from 12 months of daily order demand per plant and part:

```
safety stock   = 1.645 × std dev of daily demand × √14      (95% service level, 14-day lead time)
reorder point  = average daily demand × 14 + safety stock
target stock   = reorder point + average daily demand × 30  (30-day review period)
```

The service level, lead time, review period and date window live in one table (`dbo.report_settings`), so the whole analysis can be rerun with other values.

**DAX example:** stock is a month-end snapshot, so stock measures only look at the latest month in the current filter:

```dax
Excess Inventory Value =
CALCULATE (
    SUM ( inventory_position[excess_value] ),
    inventory_position[snapshot_date] = MAX ( inventory_position[snapshot_date] )
)
```

All measures: [dax/measures.dax](dax/measures.dax). Calculated columns: [dax/calculated_columns.dax](dax/calculated_columns.dax).

## Repository structure

```
PlantOPS-Production-Analytics/
├── README.md
├── report/
│   └── analytical_report.md        full analysis with numbers and recommendations
├── data/
│   ├── raw/                        10 source CSVs as downloaded (Jan 2024 to Aug 2026)
│   └── derived/                    9 tables exported from the SQL views, loaded by Power BI
├── sql/
│   ├── 00_create_tables.sql        database, tables, report settings
│   ├── 01_load_data.sql            BULK INSERT of the raw CSVs + row count check
│   ├── 02_schedule_adherence.sql
│   ├── 03_inventory_targets.sql
│   ├── 04_run_efficiency.sql
│   ├── 05_inventory_control.sql
│   └── 06_production_kpis.sql
├── powerbi/
│   ├── Plantops Project.pbix       3-page report
│   └── Plantops  Project.pdf       PDF export
├── dax/
│   ├── measures.dax
│   └── calculated_columns.dax
├── docs/
│   ├── data_model.md               relationships, grain, model notes
│   ├── data_dictionary.md          every table and column
│   └── data_quality_notes.md       checks and decisions
└── images/                         dashboard pages and model view
```

## How to run

**SQL**
1. Run `sql/00_create_tables.sql` in SQL Server.
2. In `sql/01_load_data.sql`, set `@DataFolder` to your `data\raw\` folder and run it. The last query checks row counts against the source.
3. Run `02` to `06` in order. `02` to `04` create the views in the `rpt` schema, and the queries below each view return the report numbers.

**Power BI**
1. Open `powerbi/Plantops Project.pbix` in Power BI Desktop.
2. Go to **Home > Transform data > Edit parameters**, and set `DataFolder` to the full path of your `data\derived\` folder, ending with a backslash.
3. Click **Refresh**.

The heatmap on the first page uses the Deneb custom visual, which is saved inside the file.

## Data

[PlantOPS demo data](https://plantopsbi.com/demo-data/) for Cascadia Industrial Products, a fictional manufacturer with 3 plants, 12 lines and 200 parts. The data is synthetic. Safety stock, reorder points and targets are my own calculations, not part of the source. 10 of the 13 files on the site are used here (labor, P&L and safety incidents are not). Details: [docs/data_dictionary.md](docs/data_dictionary.md) and [docs/data_quality_notes.md](docs/data_quality_notes.md).

---

## Author

**Mahan Raeisi** | [LinkedIn](https://www.linkedin.com/in/mahan-raeisi/)

## Copyright

Copyright © 2026 Mahan Raeisi. All rights reserved for original work.

This project is published for portfolio and educational purposes. Unauthorized reproduction, redistribution, or misrepresentation of the original work is prohibited, subject to GitHub's Terms of Service.

The source dataset remains the property of its respective owner.