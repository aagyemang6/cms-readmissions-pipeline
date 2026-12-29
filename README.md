# Hospital Readmissions Analytics Pipeline

**Live dashboard:** [U.S. Hospital Readmissions on Tableau Public](https://public.tableau.com/app/profile/anthony.agyemang/viz/us_hospital_readmissions/ReadmissionsDashboard)

**Status:** complete. Pipeline, analysis and dashboard are done, with 53 data tests: 52 pass and 1 warns by design (see Data quality notes). Every pull request is checked by CI (see Checks).

## Key findings

From 11,720 readmission ratios across 3,055 hospitals (July 2021 to June 2024), and each hospital's FY 2026 Medicare penalty. Full write-up with tables and limits: [analyses/FINDINGS.md](analyses/FINDINGS.md).

- **Readmission penalties cost hospitals an estimated $336 million in FY 2026,** across 2,304 penalized hospitals. **58 hospitals clearly worse than expected on every condition are 2% of hospitals but 9% of the dollars** ($30 million, about $510,000 each).
- **Being worst is only partly lasting.** Across FY 2023 and FY 2026, which share no discharges, about 40% of a hospital's distance from average carries over, and the FY 2023 worst hospitals improved only as much as regression to the mean predicts. **32 hospitals were worse on every condition in both periods** (1.8 times chance), carrying $18.7 million in penalties: the steadiest target list.
- **Star rating is the strongest signal.** One-star hospitals average 4.8% more readmissions than expected; five-star hospitals 3.2% fewer.
- **For-profit hospitals do worse on every one of the six conditions.** The gap is small (about 2 points more readmissions than expected, against non-profits) but consistent, and a weighted regression shows it **survives controls for state, hospital size and the share of low-income patients.** It does not single out the very worst hospitals.
- **Geography matters.** Massachusetts and New Jersey have the highest averages; Utah, Oregon and Washington the lowest.
- **221 hospitals (9%) are worse than expected on every condition they are measured on, twice what chance would produce.** A permutation test shows about half that list could be luck, so a stricter list (every ratio above 1.03, 58 hospitals) is three times chance. Star rating predicts both lists; for-profit ownership does not predict the stricter one.

These are associations, not causes.

## The question

Which U.S. hospitals have worse-than-expected 30-day readmissions, and what do they have in common, such as ownership type, state or overall star rating?

Medicare reduces payments to hospitals with excess readmissions by up to 3% under the Hospital Readmissions Reduction Program (HRRP), so the answer matters to hospital operations and finance leaders. The project also asks how many dollars those cuts cost, and where they are concentrated.

## Data

Eight public CMS files. Two from the CMS Provider Data Catalog ([data.cms.gov/provider-data](https://data.cms.gov/provider-data)), five from IPPS final rules ([FY 2026 page](https://www.cms.gov/medicare/payment/prospective-payment-systems/acute-inpatient-pps/fy-2026-ipps-final-rule-home-page); FY 2023 to FY 2025 on CMS's [archived supplemental files page](https://www.cms.gov/medicare/payment/prospective-payment-systems/acute-inpatient-pps/archived-supplemental-data-files)), and one from [data.cms.gov](https://data.cms.gov/provider-summary-by-type-of-service/medicare-inpatient-hospitals/medicare-inpatient-hospitals-by-provider):

| File | Rows | One row is |
|---|---|---|
| Hospital General Information | 5,435 | one hospital |
| Hospital Readmissions Reduction Program (FY 2026) | 18,330 | one hospital for one condition |
| HRRP Supplemental Data File (FY 2026 IPPS final rule) | 2,945 | one hospital, with its payment adjustment factor |
| FY 2026 IPPS Final Rule Impact File | 3,103 | one hospital, with its Medicare cases, case mix and wage index |
| Medicare Inpatient Hospitals - by Provider (2024) | 3,044 | one hospital, with its total Medicare inpatient payments |
| HRRP Supplemental Data Files, FY 2023 to FY 2025 (earlier IPPS final rules) | about 3,000 each | one hospital for one program year, for the trend |

The readmissions data covers 3,055 hospitals and 6 conditions, measured from July 2021 to June 2024.

## How it works

```
CMS CSV files  ->  load_cms.py  ->  BigQuery (cms_raw)  ->  dbt staging  ->  dbt marts      ->  Tableau
                                    raw text copy           typed, tested    fact + dimension    dashboard
```

1. **Load.** `load_cms.py` loads each file into BigQuery untouched, with every column as text. It reads three formats (CSV, the IPPS rule's tab-separated text, and JSON from the data.cms.gov API). The script replaces the tables on each run, so it is safe to re-run.
2. **Stage.** One dbt model per raw table, at the same grain. Each renames columns, converts text to real types, and turns CMS text codes such as "N/A" and "Not Available" into NULL.
3. **Model.** A star schema (a fact table and a dimension table joined on `facility_id`), plus a summary table:
   - `fct_readmissions`: one row per hospital per condition (18,330 rows) with the readmission measures and the business rules, such as whether a hospital is worse than expected.
   - `dim_hospitals`: one row per hospital (5,472 rows) with location, ownership group and star rating.
   - `fct_hrrp_penalties`: one row per hospital in the FY 2026 payment file (2,945 rows), with its payment adjustment factor and estimated penalty in dollars: (1 - factor) x estimated base operating DRG payments, where base payments = cases x case mix x the FY 2026 standardized amount, adjusted for local wages. The rates are dbt variables in `dbt_project.yml`.
   - `fct_hrrp_history` and `agg_hrrp_history_hospitals`: the FY 2023 to FY 2026 payment files stacked, per hospital per condition per year and per hospital per year, with the same flags as the current models. A test checks that they rebuild FY 2026 exactly as the current models do.
   - `agg_hospital_readmissions`: one row per hospital in the program (3,055 rows), with its conditions rolled up, attributes, penalty and FY 2023 flag attached, for the dashboard.
4. **Analyze.** SQL in `analyses/`, one file per question, versioned with the project. `analyses/ownership_regression.py` fits a weighted regression with standard errors clustered by hospital, to test whether the ownership gap survives other explanations. `analyses/chance_baseline.py` runs a permutation test (1,000 shuffles, fixed seed) on the dashboard exports to measure how many consistently worse hospitals chance alone would produce.
5. **Visualize.** A one-page Tableau dashboard ([live on Tableau Public](https://public.tableau.com/app/profile/anthony.agyemang/viz/us_hospital_readmissions/ReadmissionsDashboard); packaged workbook in `dashboard/us_hospital_readmissions.twbx`) for a hospital quality or operations leader:
   - **Four headline numbers:** $336 million in estimated FY 2026 penalties; 221 hospitals worse than expected on every condition (about 111 by chance); 58 clearly worse (about 20 by chance); and 32 worse on every condition in both FY 2023 and FY 2026 (about 17 by chance).
   - **A state map** and **a star rating chart** showing readmissions above or below expected, in orange and blue around "as expected".
   - **An ownership by condition heatmap,** where the for-profit row is the highest in every column, with a note that the gap is small and shrinks after controls.
   - **The list of the 58 clearly worse hospitals,** worst first, with each one's estimated penalty and whether it was also worse in FY 2023. Clicking a state on the map filters the list, and an ownership filter applies to the map, star chart and list.
   - Every number matches the SQL analysis in `analyses/`.

## Data quality notes

- **About 36% of excess readmission ratios are missing (6,610 of 18,330).** This is by design: CMS publishes a ratio only when a hospital has at least 25 eligible discharges for that condition. These values are stored as NULL and excluded from averages, never treated as 0 or 1.
- **The results therefore describe hospitals with enough volume to measure,** not all U.S. hospitals.
- **37 hospitals in the readmissions file have no row in the hospital file,** most likely because they closed, merged or were renumbered after the 2021-2024 measurement period. 29 of them have published ratios, so dropping them would lose data. They are kept in `dim_hospitals` with their name and state, NULL for other attributes, and `is_in_hospital_directory = false`.
- **CMS's 10 ownership types are grouped into 4** (Non-profit, For-profit, Physician-owned, Government) so each group is large enough to compare.
- **Facility IDs and ZIP codes are kept as text,** because many start with a zero.
- **Penalty dollars are estimates, checked two ways.** The count of hospitals penalized 1% or more (240) matches the published FY 2026 figure, and applying the same cuts to total 2024 Medicare inpatient payments gives $377 million, about 12% higher, as expected, since that total includes add-ons the penalty does not touch.
- **8 hospitals in the FY 2026 payment file appear in neither public hospital file,** most likely closed. None has a dollar estimate. The test linking them to `dim_hospitals` is set to warn, not fail, so the build reports them.
- **118 hospitals in the readmissions data are not in the payment file:** 43 are in Maryland, which is exempt from the program; CMS also leaves out hospitals not open as of its October 2025 list.

## Project structure

```
load_cms.py              loads the raw CMS files into BigQuery
dbt_project.yml          dbt project settings
profiles.yml             dbt connection settings (Google sign-in, no keys stored)
models/staging/          one cleaning model per raw table, plus tests
models/marts/            fact, dimension and hospital summary tables, plus tests
analyses/                analysis queries, the chance test, the ownership regression and FINDINGS.md
tests/                   business-rule tests that span columns
export_for_tableau.py    exports the dashboard tables to CSV (Tableau Public cannot read BigQuery)
dashboard/               Tableau workbook, its data files and the design plan
.github/workflows/ci.yml the checks that run on every pull request
.sqlfluff                SQL style rules
```

## Run it yourself

You need Python 3.10 to 3.14, a Google Cloud project with BigQuery, and the Google Cloud CLI signed in (`gcloud auth application-default login`).

```bash
python -m venv .venv
.venv/bin/pip install -r requirements.txt
export GCP_PROJECT=your-project-id             # defaults to cms-readmissions
.venv/bin/python load_cms.py cms_data        # after downloading the eight files into cms_data/ (paths in load_cms.py)
.venv/bin/dbt build --profiles-dir .
.venv/bin/python export_for_tableau.py
```

`GCP_PROJECT` sets the Google Cloud project everywhere: the loader, dbt (`profiles.yml` and the sources) and the export.

## Checks

Every pull request and every push to `main` runs [`.github/workflows/ci.yml`](.github/workflows/ci.yml). None of it needs database access:

- **SQL style:** SQLFluff lints every model, test and analysis (rules in `.sqlfluff`; three rules that conflict with the house style are turned off, with the reason written next to them).
- **dbt structure:** `dbt parse` checks every `ref`, source, test and YAML file.
- **Python:** every script must compile.
- **Reproducibility:** `analyses/chance_baseline.py` is re-run on the committed dashboard data, and its headline numbers (221 found against 111 by chance; 58 against 20) must come out exactly the same.

To run the same checks locally: `pip install -r requirements-dev.txt`, then `sqlfluff lint models tests analyses` and `dbt parse --profiles-dir .`.

## Tools

BigQuery, dbt Core, Python, SQL, Tableau Public.
