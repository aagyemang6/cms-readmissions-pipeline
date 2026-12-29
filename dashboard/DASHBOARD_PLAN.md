# Dashboard plan

**Audience:** a hospital quality or operations leader.
**The one question it answers:** which hospitals have worse-than-expected readmissions, what do they have in common, and what do the penalties cost?
**Tool:** Tableau Public. It cannot connect to BigQuery, so the dashboard reads the two CSV files in `data/`, made by `export_for_tableau.py`.

## Data sources

| File | Grain | Use it for |
|---|---|---|
| `data/hospitals.csv` | one row per hospital (3,055) | the KPI tiles, map, star rating chart and hospital list |
| `data/readmissions_by_condition.csv` | one row per hospital per condition (18,330) | the ownership by condition heatmap |

**Check these field types after connecting, before building anything:**

- `facility_id` must be a **String**. If Tableau reads it as a number, IDs such as 010001 lose their leading zero.
- `hospital_overall_rating` should be a **Number (whole)**, and dragged in as a **Dimension**, so it acts as five categories.
- `state` should get the **State/Province** geographic role, so Tableau can map it.
- `has_ratio`, `is_worse_than_expected` and every `is_...` field in `hospitals.csv` should be **Boolean**.

**After re-running `export_for_tableau.py` with new columns,** refresh the extract (Data > hospitals > Refresh), or the new fields come up empty.

## Layout (fixed size, 1200 x 900)

```
+-------------------------------------------------------------------+
| Title (the headline finding)                     subtitle / source |
+------------+------------+------------+------------+---------------+
| KPI: $ in  | KPI: worse | KPI:       | KPI: worse | Ownership     |
| penalties  | on every   | clearly    | in both    | filter        |
|            | condition  | worse      | periods    |               |
+------------+------------+------------+------------+---------------+
|  Map: average ratio by state      |  Bar: average ratio by stars   |
|                                   |                                |
+-----------------------------------+--------------------------------+
|  Heatmap: ownership x condition   |  Table: consistently worse     |
|                                   |  hospitals (scrolls)           |
+-----------------------------------+--------------------------------+
| Footnote: how to read the ratio, data period, limits, GitHub link  |
+-------------------------------------------------------------------+
```

## Sheets

**1. KPI tiles** (from `hospitals.csv`). Four big numbers, each with its chance baseline where there is one:

- Estimated FY 2026 penalties: `"$" + STR(ROUND(SUM([est_penalty_dollars]) / 1000000)) + "M"` = **$336M**
- Hospitals worse than expected on every condition measured: `SUM(IF [is_consistently_worse] THEN 1 ELSE 0 END)` = **221** (about 111 by chance)
- Hospitals clearly worse (every ratio above 1.03): `SUM(IF [is_consistently_clearly_worse] THEN 1 ELSE 0 END)` = **58** (about 20 by chance)
- Hospitals worse on every condition in both FY 2023 and FY 2026: `SUM(IF [is_consistently_worse_both_periods] THEN 1 ELSE 0 END)` = **32** (about 17 by chance)

The hospital count (3,055) is in the subtitle.

**2. Map: average ratio by state.** Filter `conditions_measured >= 3`. Color by `AVG([avg_excess_readmission_ratio])` with a **diverging** palette centered at **1.0** (blue below, orange above), so "worse than expected" reads instantly. Tooltip: state, number of hospitals, average ratio. Add a calculated field `COUNT([facility_id])` and hide states with fewer than 15 hospitals, as in the analysis.

**3. Bar: average ratio by star rating.** Filter `conditions_measured >= 3`. Rows: star rating (1 to 5, then "no rating"). Bars: `AVG([avg_excess_readmission_ratio])`. Add a **reference line at 1.0**, labelled "As expected". Start the axis near 0.9, not 0, and say so in the subtitle, because the differences are a few percent.

**4. Heatmap: ownership by condition**. Title notes that the for-profit gap is small and shrinks after controls (FINDINGS section 3) (from `readmissions_by_condition.csv`). Filter `has_ratio = True` and `ownership_group` not null. Columns: condition. Rows: ownership group. Color: `AVG([excess_readmission_ratio])`, same diverging palette as the map. Label each cell with the value to two decimals. The For-profit row should be orange in every column.

**5. Table: clearly worse hospitals.** Filter `is_consistently_clearly_worse = True` (58 rows): the stricter list, three times what chance would produce. Columns: hospital, state, ownership, stars, conditions measured, "Also worse in FY 2023" (`is_consistently_worse_both_periods`, Yes for 13), estimated penalty (`$` + thousands), average ratio. Sort by average ratio, highest first.

## Interactivity

- **Click a state on the map** to filter the hospital table to that state (Dashboard > Actions > Filter).
- **Ownership filter** applied to the map, star chart and table.
- Keep it to these two. More filters make a dashboard harder to read, not easier.

## Text

- **Title:** a finding, not a topic: "Readmission penalties will cost hospitals an estimated $336M in FY 2026. 58 hospitals are clearly worse than expected on every measure, and low star ratings are the strongest signal." (An earlier title called for-profit ownership a common thread; the regression and chance test do not support that.)
- **Subtitle:** "3,055 hospitals, 30-day readmissions for 6 conditions, Medicare patients, July 2021 to June 2024. Source: CMS Hospital Readmissions Reduction Program."
- **Footnote:** "Excess readmission ratio = predicted / expected readmissions. Above 1.0 means more readmissions than expected for that hospital's patients. Hospitals with fewer than 25 cases for a condition have no ratio. Patterns shown are associations, not causes. Code and method: github.com/aagyemang6/cms-readmissions-pipeline"

## Check your numbers against the analysis

| Where | Expected |
|---|---|
| KPI tiles | $336M / 221 / 58 / 32 |
| Star rating bars (1 to 5) | 1.048, 1.024, 1.006, 0.986, 0.968 |
| Map, highest state | Massachusetts, 1.037 |
| Map, lowest state (15+ hospitals) | Utah, 0.958 |
| Heatmap, For-profit row | highest in every condition |
| Table | 58 rows, 13 marked "Also worse in FY 2023" |

If a number doesn't match, the usual cause is a missing `conditions_measured >= 3` filter, or Tableau summing where it should average.

## Publishing

1. File > Export Packaged Workbook, and save it as `dashboard/us_hospital_readmissions.twbx`. Use the packaged `.twbx`, not a plain `.twb`: Tableau Public needs the data extracts, and a `.twb` only points to temporary copies that Tableau deletes.
2. File > Save to Tableau Public. Sign in or create a free Tableau Public account.
3. Copy the published URL for the README and resume.
