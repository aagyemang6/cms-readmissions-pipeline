# Hospital Readmissions Analytics Pipeline

**Live dashboard:** [U.S. Hospital Readmissions on Tableau Public](https://public.tableau.com/app/profile/anthony.agyemang/viz/us_hospital_readmissions/ReadmissionsDashboard)

**Status:** complete. Pipeline, analysis and dashboard are done, with 28 data tests, all passing.

## Key findings

From 11,720 readmission ratios across 3,055 hospitals (July 2021 to June 2024). Full write-up with tables and limits: [analyses/FINDINGS.md](analyses/FINDINGS.md).

- **Star rating is the strongest signal.** One-star hospitals average 4.8% more readmissions than expected; five-star hospitals 3.2% fewer.
- **For-profit hospitals do worse on every one of the six conditions.** The gap is small (about 1.7% more readmissions than expected, against non-profits) but consistent.
- **Geography matters.** Massachusetts and New Jersey have the highest averages; Utah, Oregon and Washington the lowest.
- **221 hospitals (9%) are worse than expected on every condition they are measured on,** a manageable list for targeted follow-up programs.

These are associations, not causes.

## The question

Which U.S. hospitals have worse-than-expected 30-day readmissions, and what do they have in common, such as ownership type, state or overall star rating?

Medicare reduces payments to hospitals with excess readmissions by up to 3% under the Hospital Readmissions Reduction Program (HRRP), so the answer matters to hospital operations and finance leaders.

## Data

Three public files from the CMS Provider Data Catalog ([data.cms.gov/provider-data](https://data.cms.gov/provider-data)):

| File | Rows | One row is |
|---|---|---|
| Hospital General Information | 5,435 | one hospital |
| Hospital Readmissions Reduction Program (FY 2026) | 18,330 | one hospital for one condition |
| Unplanned Hospital Visits - Hospital | 67,018 | one hospital for one measure |

The readmissions data covers 3,055 hospitals and 6 conditions, measured from July 2021 to June 2024.

## How it works

```
CMS CSV files  ->  load_cms.py  ->  BigQuery (cms_raw)  ->  dbt staging  ->  dbt marts      ->  Tableau
                                    raw text copy           typed, tested    fact + dimension    dashboard
```

1. **Load.** `load_cms.py` loads each file into BigQuery untouched, with every column as text. The script replaces the tables on each run, so it is safe to re-run.
2. **Stage.** One dbt model per raw table, at the same grain. Each renames columns, converts text to real types, and turns CMS text codes such as "N/A" and "Not Available" into NULL.
3. **Model.** A star schema (a fact table and a dimension table joined on `facility_id`), plus a summary table:
   - `fct_readmissions`: one row per hospital per condition (18,330 rows) with the readmission measures and the business rules, such as whether a hospital is worse than expected.
   - `dim_hospitals`: one row per hospital (5,472 rows) with location, ownership group and star rating.
   - `agg_hospital_readmissions`: one row per hospital in the program (3,055 rows), with its conditions rolled up and attributes attached, for the dashboard.
4. **Analyze.** SQL in `analyses/`, one file per question, versioned with the project.
5. **Visualize.** A one-page Tableau dashboard ([live on Tableau Public](https://public.tableau.com/app/profile/anthony.agyemang/viz/us_hospital_readmissions/ReadmissionsDashboard); workbook in `dashboard/us_hospital_readmissions.twb`) for a hospital quality or operations leader:
   - **Three headline numbers:** 3,055 hospitals in the program, 48.1% of published ratios worse than expected, and 221 hospitals worse than expected on every condition measured.
   - **A state map** and **a star rating chart** showing readmissions above or below expected, in orange and blue around "as expected".
   - **An ownership by condition heatmap,** where the for-profit row is the highest in every column.
   - **The list of the 221 consistently worse hospitals,** worst first. Clicking a state on the map filters the list, and an ownership filter applies to the map, star chart and list.
   - Every number matches the SQL analysis in `analyses/`.

## Data quality notes

- **About 36% of excess readmission ratios are missing (6,610 of 18,330).** This is by design: CMS publishes a ratio only when a hospital has at least 25 eligible discharges for that condition. These values are stored as NULL and excluded from averages, never treated as 0 or 1.
- **The results therefore describe hospitals with enough volume to measure,** not all U.S. hospitals.
- **37 hospitals in the readmissions file have no row in the hospital file,** most likely because they closed, merged or were renumbered after the 2021-2024 measurement period. 29 of them have published ratios, so dropping them would lose data. They are kept in `dim_hospitals` with their name and state, NULL for other attributes, and `is_in_hospital_directory = false`.
- **CMS's 10 ownership types are grouped into 4** (Non-profit, For-profit, Physician-owned, Government) so each group is large enough to compare.
- **Facility IDs and ZIP codes are kept as text,** because many start with a zero.

## Project structure

```
load_cms.py              loads the raw CSV files into BigQuery
dbt_project.yml          dbt project settings
profiles.yml             dbt connection settings (Google sign-in, no keys stored)
models/staging/          one cleaning model per raw table, plus tests
models/marts/            fact, dimension and hospital summary tables, plus tests
analyses/                analysis queries and FINDINGS.md
tests/                   business-rule tests that span columns
export_for_tableau.py    exports the dashboard tables to CSV (Tableau Public cannot read BigQuery)
dashboard/               Tableau workbook, its data files and the design plan
```

## Run it yourself

You need Python 3.10 to 3.14, a Google Cloud project with BigQuery, and the Google Cloud CLI signed in (`gcloud auth application-default login`).

```bash
python -m venv .venv
.venv/bin/pip install -r requirements.txt
.venv/bin/python load_cms.py cms_data        # after downloading the three CSV files into cms_data/
.venv/bin/dbt build --profiles-dir .
```

Change the project name in `load_cms.py`, `profiles.yml` and `models/staging/_sources.yml` to your own.

## Tools

BigQuery, dbt Core, Python, SQL, Tableau Public.
