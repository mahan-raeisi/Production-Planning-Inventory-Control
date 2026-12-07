# PlantOPS: Production Planning and Inventory Control Report

**Company:** Cascadia Industrial Products (fictional), 3 plants, 12 production lines, 200 parts
**Period:** September 2025 to August 2026 (stock figures at the 31 August 2026 month end)
**Sources:** `sql/02` to `sql/06`, Power BI report in `powerbi/`

---

## Summary

1. **The company doesn't hold too much stock. It holds the wrong stock.** Inventory is worth $6.9M, close to the $7.5M the stock policy would hold on average. But 69% of that money sits in 59 overstocked positions, while 264 of the 400 plant/part positions (66%) are out of stock or below safety stock.
2. **$3.13M is above target stock.** At a 20% yearly carrying cost, that is about $626K a year. Ten positions hold 80% of the excess, and nine of them are Panel Assemblies or Enclosures at the Reno and Portland plants.
3. **$224K of overstock could fix 48 short positions right away**, just by moving parts between plants. 25 of those positions are out of stock today.
4. **Lines produce 87.5% of the schedule.** That is 1.15M units short over 52 weeks, and 406 of 624 line-weeks came in below 90%. All 12 lines sit between 86.2% and 88.8%, so the problem is the plan, not one weak line.
5. **OEE is 66.4%.** Speed (performance 77.6%) is the biggest loss, not stoppages (availability 87.1%) or scrap (quality 98.3%). The two Panel Assembly lines are among the three worst, and Panel Assemblies carry 62% of the company's cost of goods sold.

---

## 1. Inventory control

![Inventory vs Target page](../images/Plantops%20%20Project_002.jpg)

### 1.1 Where the money sits

| Stock status | Positions | Share of positions | Inventory value | Share of value |
| --- | ---: | ---: | ---: | ---: |
| Out of stock | 103 | 25.8% | $0 | 0.0% |
| Below safety stock | 161 | 40.3% | $890,295 | 12.9% |
| Within target | 77 | 19.3% | $1,238,566 | 17.9% |
| Overstock | 59 | 14.8% | $4,790,359 | 69.2% |
| **Total** | **400** | | **$6,919,221** | |

If every position were run to policy (safety stock plus half of a 30-day order cycle), the company would hold about **$7.5M**. Actual stock is **$6.9M**, so the total is about right. The 341 positions that are not overstocked share only $2.1M between them. That is why two thirds of them are short.

This picture is stable. Every month end from September 2025 to August 2026 had between 249 and 273 positions at risk and between 55 and 75 overstocked.

### 1.2 Shortage

**264 positions (66%) are at risk at the August month end:** 103 out of stock and 161 below safety stock.

| | Out of stock | Below safety stock |
| --- | ---: | ---: |
| Positions | 103 | 161 |
| Daily demand on these positions | 713 units | 1,364 units |
| Daily demand at list price | $48,432 | $122,014 |
| Cost to bring them back to safety stock | $981,940 | $1,579,760 |
| Cost to bring them back to the reorder point | $1,449,874 | $2,789,102 |

Running out is not a one-off. Only **8 of the 400 positions** never ran out in the 12 months. **66 positions ran out in 5 or more of the 12 month ends.**

| Months out of stock (of 12) | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Positions | 8 | 53 | 96 | 92 | 85 | 43 | 15 | 6 | 2 |

The ten most expensive shortages are all A-class parts, and eight of them are Panel Assemblies:

| Plant | Part | Family | Safety stock | Daily demand | Daily sales lost at list price |
| --- | --- | --- | ---: | ---: | ---: |
| RNO | CIP-PNL-0004 | Panel Assemblies | 602 | 10.5 | $3,642 |
| RNO | CIP-PNL-0001 | Panel Assemblies | 184 | 8.1 | $3,058 |
| PDX | CIP-PNL-0001 | Panel Assemblies | 179 | 7.4 | $2,793 |
| RNO | CIP-PNL-0038 | Panel Assemblies | 190 | 6.7 | $2,402 |
| PDX | CIP-PNL-0014 | Panel Assemblies | 178 | 5.5 | $2,036 |
| PDX | CIP-PNL-0016 | Panel Assemblies | 226 | 7.1 | $1,775 |
| RNO | CIP-ENC-0028 | Enclosures | 188 | 8.8 | $1,655 |
| RNO | CIP-PNL-0020 | Panel Assemblies | 161 | 6.4 | $1,609 |
| PDX | CIP-PNL-0021 | Panel Assemblies | 219 | 8.3 | $1,564 |
| RNO | CIP-ENC-0022 | Enclosures | 170 | 6.8 | $1,376 |

### 1.3 Overstock

**59 positions are above target stock, holding $3.13M more than they should.** Carrying that excess costs roughly **$626K a year** at 20% of its value.

| Family | Overstock positions | Value above target | Carrying cost per year (20%) |
| --- | ---: | ---: | ---: |
| Panel Assemblies | 10 | $2,194,854 | $438,971 |
| Enclosures | 9 | $552,684 | $110,537 |
| Brackets | 30 | $286,317 | $57,263 |
| Cable Management | 8 | $94,245 | $18,849 |
| Fasteners | 2 | $1,677 | $335 |
| **Total** | **59** | **$3,129,777** | **$625,955** |

Brackets have the most overstocked positions, but Panel Assemblies hold 70% of the excess money. Ten positions hold $2.49M, or 80% of it:

| Plant | Part | Family | On hand | Target | Days of supply | Value above target |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| PDX | CIP-PNL-0032 | Panel Assemblies | 7,331 | 862 | 749 | $853,390 |
| RNO | CIP-PNL-0014 | Panel Assemblies | 2,317 | 467 | 362 | $479,428 |
| RNO | CIP-PNL-0022 | Panel Assemblies | 2,172 | 647 | 225 | $427,458 |
| RNO | CIP-PNL-0002 | Panel Assemblies | 2,190 | 419 | 388 | $251,588 |
| RNO | CIP-ENC-0010 | Enclosures | 1,609 | 484 | 237 | $132,098 |
| RNO | CIP-ENC-0034 | Enclosures | 1,197 | 478 | 195 | $91,299 |
| BOI | CIP-BRK-0034 | Brackets | 5,684 | 295 | 1,414 | $74,314 |
| PDX | CIP-ENC-0001 | Enclosures | 1,062 | 506 | 171 | $66,142 |
| RNO | CIP-ENC-0006 | Enclosures | 1,031 | 645 | 119 | $58,691 |
| RNO | CIP-ENC-0036 | Enclosures | 1,165 | 402 | 201 | $57,248 |

Part CIP-PNL-0032 at Portland alone has two years of stock. Part CIP-PNL-0014 is in the table twice for opposite reasons: Reno holds 362 days of it, while Portland is out of stock.

### 1.4 ABC classification

Parts were ranked by cost of goods sold over the 12 months.

| Class | Parts | COGS | Share of COGS |
| --- | ---: | ---: | ---: |
| A | 57 | $50.9M | 80.0% |
| B | 42 | $9.5M | 15.0% |
| C | 101 | $3.2M | 5.0% |

All 40 Fasteners are C items, and 38 of the 40 Panel Assemblies are A items.

**A items are not better protected than C items.** Over the 12 month ends, A positions were out of stock 25.3% of the time, B 26.6% and C 25.1%. A good policy would make A shortages rare. At the same time, A items hold **82% of the excess value** ($2.57M of $3.13M). The same class is both the most short and the most overstocked, depending on the plant.

### 1.5 Moving stock between plants

Some parts are overstocked at one plant and short at another. For each short position, I matched it with the plant holding the most surplus of that part, and moved the smaller of (surplus above target) and (gap to safety stock).

| | Result |
| --- | ---: |
| Short positions that can be helped | 48 |
| of which out of stock today | 25 |
| Positions fully back to safety stock | 34 |
| Units to move | 5,431 |
| Value moved (standard cost) | $223,827 |

This costs freight only and no new production. The most valuable single transfer is 178 units of CIP-PNL-0014 from Reno to Portland ($46K).

### 1.6 Stock age

Based on `last_movement_date` at the August month end:

| Days since last movement | Positions | Value | Share of value |
| --- | ---: | ---: | ---: |
| 0-30 | 224 | $5,587,516 | 80.8% |
| 31-90 | 32 | $753,710 | 10.9% |
| 91-180 | 1 | $2,629 | 0.0% |
| Over 180 | 40 | $575,366 | 8.3% |

**$575K (8.3%) has not moved in over six months.** $344K of it is Panel Assemblies and $202K is Enclosures. Each of these positions needs a decision: sell, rework, transfer or write down.

### 1.7 Turns and days on hand

Turns = COGS ÷ average month-end inventory value. DIO = 365 ÷ turns.

| Family | COGS | Average inventory | Turns | DIO (days) |
| --- | ---: | ---: | ---: | ---: |
| Brackets | $2.03M | $386K | 5.3 | 69.4 |
| Cable Management | $3.05M | $345K | 8.8 | 41.3 |
| Enclosures | $18.71M | $1.98M | 9.4 | 38.7 |
| Panel Assemblies | $39.61M | $4.02M | 9.8 | 37.1 |
| Fasteners | $0.27M | $12K | 22.2 | 16.4 |
| **Company** | **$63.66M** | **$6.75M** | **9.4** | **38.7** |

By plant, DIO is 33.4 days at Portland, 43.6 at Reno and 46.4 at Boise.

From a working-capital view, each day of DIO is about **$174K of cash** ($63.66M ÷ 365). Bringing Reno and Boise down to Portland's 33 days would free about $0.9M.

### 1.8 Delivery to customers

| Plant | Shipped order lines | On time | Average days late (late lines only) |
| --- | ---: | ---: | ---: |
| Reno | 4,640 | 94.1% | 3.9 |
| Boise | 6,452 | 94.6% | 3.8 |
| Portland | 6,461 | 95.0% | 4.0 |
| **Company** | **17,553** | **94.6%** | **3.9** |

The weakest month was December 2025 (92.8%). August 2026 shows 97.6%, but it still has 605 open order lines, so it will drop as late orders ship.

I matched each order line with the stock status of its plant and part at the previous month end. On-time delivery is almost the same for every status: 94.7% when the part was out of stock and 95.0% when it was within target. In this data, month-end stock does not drive delivery. In a real plant, this is the first thing I would check with the planners, because it usually means stock is being replenished within the month or orders are expedited.

---

## 2. Production planning

![Performance to Schedule page](../images/Plantops%20%20Project_001.jpg)

### 2.1 Performance to schedule

| | Value |
| --- | ---: |
| Scheduled units (52 weeks) | 9,180,542 |
| Produced units | 8,028,613 |
| Shortfall | 1,151,929 |
| Schedule adherence | 87.5% |
| Line-weeks below 80% (red on the heatmap) | 56 of 624 (9%) |
| Line-weeks below 90% | 406 of 624 (65%) |
| Line-weeks at 95% or more (green on the heatmap) | 61 of 624 (10%) |
| Line-weeks from 80% to under 95% (grey) | 507 of 624 (81%) |

By plant, adherence is 88.0% at Portland, 87.7% at Reno and 87.3% at Boise. Boise accounts for 848K of the 1.15M missing units, but only because its two fastener lines run very high volumes (640 to 693 units per hour).

| Line | Family | Adherence | Units short | Weeks below 90% |
| --- | --- | ---: | ---: | ---: |
| BOI-02 | Fasteners | 86.2% | 317,424 | 30 |
| PDX-02 | Enclosures | 86.5% | 18,198 | 35 |
| PDX-03 | Panel Assemblies | 86.7% | 10,511 | 38 |
| RNO-01 | Enclosures | 87.1% | 19,165 | 40 |
| BOI-03 | Brackets | 87.2% | 62,292 | 33 |
| PDX-05 | Cable Management | 87.3% | 36,992 | 35 |
| BOI-04 | Cable Management | 87.4% | 35,404 | 34 |
| RNO-03 | Brackets | 87.8% | 121,258 | 34 |
| RNO-02 | Panel Assemblies | 87.8% | 7,969 | 32 |
| BOI-01 | Fasteners | 88.0% | 433,367 | 32 |
| PDX-01 | Enclosures | 88.4% | 29,101 | 30 |
| PDX-04 | Brackets | 88.8% | 60,248 | 32 |

The spread between the best and the worst line is only 2.6 points. When every line misses by about the same amount, the plan is the problem. Lines actually run at **67.6% of their ideal rate** (Run Rate % on the dashboard). An 87.5% adherence means the schedule is loaded at roughly **77% of ideal rate**. The plan assumes about 10 points more speed than the lines have shown in a year. There are two options: schedule at the rate the lines really achieve, or close the speed gap. Until one of them happens, the 95% adherence target in the report will not be reached.

### 2.2 OEE

![Run Efficiency page](../images/Plantops%20%20Project_003.jpg)

| | Availability | Performance | Quality | OEE |
| --- | ---: | ---: | ---: | ---: |
| Company | 87.1% | 77.6% | 98.3% | **66.4%** |

| Line | Family | Availability | Performance | Quality | OEE |
| --- | --- | ---: | ---: | ---: | ---: |
| BOI-03 | Brackets | 86.5% | 64.8% | 97.7% | 54.8% |
| PDX-03 | Panel Assemblies | 86.7% | 67.6% | 94.8% | 55.5% |
| RNO-02 | Panel Assemblies | 87.4% | 71.5% | 94.8% | 59.3% |
| PDX-01 | Enclosures | 87.4% | 73.9% | 95.7% | 61.9% |
| PDX-02 | Enclosures | 87.1% | 74.7% | 95.8% | 62.3% |
| RNO-03 | Brackets | 87.5% | 74.5% | 97.8% | 63.8% |
| PDX-04 | Brackets | 86.7% | 75.5% | 97.8% | 64.0% |
| BOI-01 | Fasteners | 87.3% | 76.6% | 98.8% | 66.0% |
| BOI-04 | Cable Management | 87.6% | 77.1% | 98.2% | 66.3% |
| RNO-01 | Enclosures | 86.2% | 81.7% | 95.8% | 67.5% |
| PDX-05 | Cable Management | 86.5% | 83.1% | 98.2% | 70.6% |
| BOI-02 | Fasteners | 87.3% | 85.5% | 98.8% | 73.7% |

Availability is almost flat across lines (86.2% to 87.6%), so stoppages are not what separates good lines from bad ones. Performance is: it ranges from 64.8% to 85.5%.

**Panel Assemblies is where production and inventory meet.** Both Panel lines (PDX-03 and RNO-02) are in the bottom three for OEE, and they also have the highest scrap (5.2%). Panel Assemblies are 62% of COGS, 8 of the 10 costliest shortages, and 70% of the excess stock. Over the year, the two lines made 119K good units against 225K ordered (53%). The other families made far more than was ordered, which suggests the order file doesn't hold all of their demand. So this ratio is a direction, not an exact balance.

### 2.3 Downtime and changeovers

Lines were stopped for **7,530 hours**, 12.9% of all operating hours. 69% of that was unplanned.

| Reason | Hours | Share |
| --- | ---: | ---: |
| Changeover / setup | 1,457 | 19.3% |
| Equipment failure | 1,407 | 18.7% |
| Material shortage | 1,270 | 16.9% |
| Quality hold | 677 | 9.0% |
| Operator unavailable | 552 | 7.3% |
| Other | 531 | 7.0% |
| Upstream starvation | 511 | 6.8% |
| Meetings / training | 454 | 6.0% |
| Scheduled maintenance | 430 | 5.7% |
| Power / utilities | 240 | 3.2% |

Equipment failure and material shortage together cost 2,677 hours, more than all planned downtime combined (2,341 hours).

**Changeovers:**
- 10,425 runs in 12 months, averaging 5.6 hours each. That is about 2.4 part changes per line per day.
- Setup time was logged on only **2,952 changeovers (28%)**, averaging 29.6 minutes each. The 1,457 changeover hours are probably understated.
- Each line lost between 102 and 145 hours to changeovers, 2.0% to 2.9% of its operating time. At ideal rate, that is about **283K units**, a quarter of the yearly schedule shortfall. BOI-01 alone lost about 100K units.
- Longer runs did not run faster here. 4-hour runs averaged 71.0% of ideal rate and 6-hour runs 67.2%. On the scatter chart, the lines split into two groups by shift pattern (3-shift lines average about 6 hours per run, 2-shift lines about 5.4) and not by speed. Fewer changeovers would win back setup hours, but the bigger gain is in run speed.

---

## 3. Recommendations

| # | Action | Size of the prize |
| --- | --- | --- |
| 1 | Move surplus stock between plants for the 48 matched positions, starting with CIP-PNL-0014 (Reno to Portland). | 25 stock-outs fixed, $224K of stock put to use |
| 2 | Freeze replenishment on the 59 overstocked positions until they fall to target. Start with the top 10, which hold $2.49M. | $3.13M of cash, about $626K a year in carrying cost |
| 3 | Set service levels by ABC class, e.g. 98% for A items and 90% for C items, in place of one 95% level for every part. | A items are out of stock 25% of the time today, the same as C items |
| 4 | Review the 40 positions with no movement in over 180 days: sell, rework, transfer or write down. | $575K |
| 5 | Load schedules at the rate the lines actually achieve (about 68% of ideal), or set a speed improvement target per line. | Adherence from 87.5% toward 95% |
| 6 | Make Panel Assemblies the first improvement project: performance and scrap on PDX-03 and RNO-02. | 62% of COGS, most of the costliest shortages |
| 7 | Log setup time on every changeover before starting a quick-changeover program. | Only 28% are logged today |
| 8 | Tackle equipment failure and material shortage first among unplanned stops. | 2,677 hours a year |

---

## 4. Method and assumptions

- **Window:** 1 September 2025 to 31 August 2026. Weekly figures use the 52 full weeks. The week starting 31 August 2026 has only one day of data.
- **Stocking location:** the data has no warehouses, so each plant is a stocking location, and demand is taken from `fact_orders.plant_id`.
- **Safety stock and targets** are not in the source data. They are calculated from daily order demand: safety stock = 1.645 × daily standard deviation × √14 (95% service level, 14-day lead time); reorder point = daily demand × 14 + safety stock; target = reorder point + daily demand × 30.
- **Missing snapshot rows:** a plant/part with orders but no stock row in a month counts as 0 on hand.
- **Carrying cost:** 20% of value a year, at the low end of the usual 20% to 30% range.
- **ABC:** based on COGS from orders over the window (80% / 15% / 5%).
- **OEE:** calculated per operating hour. Availability = run time ÷ operating time, performance = units ÷ (run time × ideal rate), quality = good units ÷ units.
- **Rebalancing:** a short position takes stock from the single plant with the largest surplus of the same part. Transport cost and lead time are not included.
- **Data:** synthetic. The order, production and inventory files were generated separately, so units don't fully reconcile between them. See `docs/data_quality_notes.md`.

| Section | SQL file |
| --- | --- |
| 1.1 to 1.8 | `sql/03_inventory_targets.sql`, `sql/05_inventory_control.sql` |
| 2.1 | `sql/02_schedule_adherence.sql`, `sql/06_production_kpis.sql` |
| 2.2 to 2.3 | `sql/04_run_efficiency.sql`, `sql/06_production_kpis.sql` |
