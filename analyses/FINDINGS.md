# Findings

**Question:** which U.S. hospitals have worse-than-expected 30-day readmissions, and what do they have in common?

**Data:** CMS Hospital Readmissions Reduction Program, FY 2026 (discharges from July 2021 to June 2024). 3,055 hospitals, 6 conditions, 11,720 published excess readmission ratios. A ratio above 1.0 means more readmissions than CMS expected for that hospital's patients.

**Method:** the SQL for every number below is in this folder (`a1` to `a7`), plus `chance_baseline.py` for the chance test in section 4 and `ownership_regression.py` for the regression in section 2. Section 6 adds the FY 2023 to FY 2025 payment files (`a8` to `a10`). Hospital-level comparisons use one value per hospital, the average of its condition ratios, and include only the 2,392 hospitals measured on at least 3 conditions. Ranges are 95% confidence intervals for the group average.

## Summary

**Readmission penalties cost hospitals an estimated $336 million in FY 2026.** 2,304 of 2,945 hospitals (78%) are penalized. The 221 consistently worse hospitals (below) are 7% of hospitals but carry 17% of the dollars, $58 million, averaging $267,000 each against $103,000 for the rest. Half of all penalty dollars fall on the top 10% of penalized hospitals. Details in section 5.

1. **Star rating is the strongest signal.** One-star hospitals average 4.8% more readmissions than expected; five-star hospitals 3.2% fewer. 32% of one-star hospitals are worse than expected on every condition they are measured on, against 2% of five-star hospitals.
2. **For-profit hospitals are worse than expected more often, on every one of the six conditions.** Their average ratio is 1.016 (1.012 to 1.021), against 0.999 for non-profits (0.997 to 1.001). The ranges do not overlap, so this is unlikely to be chance, but the gap is small: about 1.7% more readmissions than expected. **It survives controls for state, hospital size and the share of low-income patients** (about 2 points, weighted by volume), so it is not explained by where for-profit hospitals are or whom they serve. See the regression in section 2.
3. **Geography matters.** Massachusetts, New Jersey, Florida and Illinois have the highest averages; Utah, Oregon, Washington, Colorado and the Upper Midwest the lowest.
4. **221 hospitals (9%) are worse than expected on every condition measured, twice what chance would produce (about 111).** So the pattern is real, but about half the list could be luck. A stricter list of **58 hospitals, clearly worse (ratio above 1.03) on every condition,** is three times chance. They carry 9% of penalty dollars ($30 million, about $510,000 each) and average 2.1 stars. The for-profit link does not hold on the stricter list.
5. **Being worst is only partly a lasting trait.** Comparing FY 2023 with FY 2026, which share no discharges, about 40% of a hospital's distance from average carries over. The FY 2023 worst hospitals improved, but by no more than regression to the mean predicts. **32 hospitals were worse on every condition in both periods** (1.8 times chance), a short list of likely lasting problems carrying $18.7 million in FY 2026 penalties.

## 1. Star rating

| Star rating | Hospitals | Average ratio | 95% range | Worse on every condition |
|---|---|---|---|---|
| 1 | 139 | 1.048 | 1.040 to 1.056 | 31.7% |
| 2 | 523 | 1.024 | 1.021 to 1.028 | 16.8% |
| 3 | 756 | 1.006 | 1.003 to 1.009 | 8.1% |
| 4 | 690 | 0.986 | 0.983 to 0.989 | 3.0% |
| 5 | 261 | 0.968 | 0.963 to 0.973 | 2.3% |

Each step up in stars lowers the average ratio, with no overlap between neighbouring groups.

**Caveat:** readmissions are one of the measure groups that feed the star rating, so part of this link is built in. The useful point is how large the gap is, and that star rating is a quick, public flag for readmission risk.

## 2. Ownership

**Within each condition** (`a1`), for-profit hospitals have the highest average ratio for every one of the six conditions. Comparing within each condition rules out the explanation that for-profit hospitals simply treat a different mix of conditions.

**At hospital level** (`a2`):

| Ownership | Hospitals | Average ratio | 95% range | Worse on every condition |
|---|---|---|---|---|
| For-profit | 424 | 1.016 | 1.012 to 1.021 | 13.0% |
| Government | 296 | 1.002 | 0.997 to 1.006 | 9.1% |
| Physician-owned | 11 | 1.000 | 0.976 to 1.025 | 9.1% |
| Non-profit | 1,646 | 0.999 | 0.997 to 1.001 | 8.3% |

**Physician-owned hospitals** look best in the raw numbers, driven by hip and knee replacement (average 0.911 across 47 hospitals). Most are small surgical hospitals, so only 11 have enough conditions for the hospital-level view, and their range is too wide to rank them.

### Does the for-profit gap survive other explanations? (`ownership_regression.py`)

For-profit hospitals are more common in some states, differ in size, and serve different patients, and any of these could produce the gap. A regression holds them fixed. Each row is one hospital's ratio for one condition (11,447 rows, 2,762 hospitals in the FY 2026 program), weighted by that condition's eligible discharges, with standard errors clustered by hospital. The outcome is readmissions vs expected in percentage points, so +2.0 means 2 points more than a comparable non-profit.

| Model | For-profit vs non-profit (95% CI) |
|---|---|
| 1. Within condition | +2.44 (+1.57 to +3.31) |
| 2. + state | +2.30 (+1.45 to +3.15) |
| 3. + hospital size + peer group (share of low-income patients) | **+1.98 (+1.16 to +2.80)** |
| 4. + star rating | +0.80 (+0.05 to +1.54) |
| Model 3 without weights | +1.46 (+0.96 to +1.96) |

- **The gap is not explained by state, size or patient mix.** Those controls remove about a fifth of it, and it stays clearly above zero, weighted or not. (The weighted gap is larger than the unweighted one, so the gap is wider where volumes are high.)
- **Star rating absorbs most of what is left.** But readmissions are one of the inputs to the star rating, so model 4 partly controls for the outcome itself. Read +0.8 as a floor, not the true gap: for-profit hospitals have lower star ratings partly *because* of their readmissions.
- **Government hospitals are no different from non-profits** in any model. **Physician-owned hospitals do better** (about 7 points in model 3), but there are few of them and their range is wide.
- **Low-income patients matter even within the risk-adjusted ratio.** Hospitals in the peer group with the most dual-eligible patients run 2.3 points worse than the middle group (+0.65 to +3.96), and those with the fewest run 2.2 points better. The ratio adjusts for patients' health, not their income; CMS's peer groups correct for this in the penalty, but not in the ratio itself.
- **Hospital size has no clear effect** once the rest is held fixed.
- **State still matters:** with everything else fixed, state effects range from 8 points better than California (Idaho) to 4 points worse (Florida).

The regression explains 14% of the variation in model 3 (21% with star rating), so most of what makes one hospital's readmissions worse than another's is not in this data.

## 3. States

States with at least 15 qualifying hospitals (`a4`):

- **Highest:** Massachusetts 1.037, New Jersey 1.027, Florida 1.022, Illinois 1.018.
- **Lowest:** Utah 0.958, Oregon 0.961, Washington 0.964, Colorado 0.970, Kansas 0.973, Iowa 0.974.
- In Massachusetts and New Jersey, about 1 in 4 hospitals is worse than expected on every condition. In Washington, Oregon, Utah, Iowa, Kansas and Wisconsin, none are.

State differences may reflect things the ratio does not adjust for, such as local health systems, follow-up care after discharge, and patients' social circumstances. Ownership mix also differs by state. These results show where to look, not why.

## 4. Consistently worse hospitals

Of 2,392 hospitals measured on at least 3 conditions, **221 (9.2%) are worse than expected on every one.** Compared with the rest, they have lower star ratings (2.35 against 3.26) and are more often for-profit (25% against 17%). They are listed in the `agg_hospital_readmissions` table (`is_consistently_worse = true`) and on the dashboard.

### How many of these would chance produce?

About 48% of ratios are above 1.0, and a quarter are within 0.02 of it. So a hospital measured on 3 conditions has roughly a 1 in 9 chance of being "worse on every one" with no real problem at all. To measure this, `chance_baseline.py` runs a permutation test: within each condition, it shuffles the ratios randomly across hospitals 1,000 times. That keeps each condition's real spread but breaks any link between a hospital's conditions, then it counts the consistently worse hospitals each time.

| Worse means ratio above | Hospitals found | Expected by chance (95% range) | Found / chance | Share not explained by chance | Share of penalty dollars |
|---|---|---|---|---|---|
| 1.00 | 221 | 111 (93 to 129) | 2.0x | 50% | 17.3% |
| 1.01 | 149 | 66 (52 to 81) | 2.3x | 56% | 13.7% |
| 1.02 | 95 | 37 (26 to 49) | 2.6x | 61% | 11.3% |
| **1.03** | **58** | **20 (12 to 29)** | **2.9x** | **65%** | **8.8%** |
| 1.05 | 19 | 5 (1 to 11) | 3.6x | 72% | 5.8% |

No shuffle reached the real count at any threshold, so **hospitals really are consistently worse more often than chance allows.** But at 1.0, about half of the 221 could be there by luck. Raising the bar trades list size for confidence. **1.03 is used as the stricter flag** (`is_consistently_clearly_worse`, set by the `clearly_worse_ratio_threshold` var): two thirds of its 58 hospitals are more than chance, and the list is still large enough to compare groups. At 1.05 only 19 hospitals remain.

The same holds in the other direction: 282 hospitals are better than expected on every condition, against about 148 by chance.

### Do the patterns hold on the stricter list? (`a7`)

| Group | Hospitals | Average stars | For-profit | Average ratio | Penalty | Average penalty |
|---|---|---|---|---|---|---|
| Clearly worse on every condition (above 1.03) | 58 | 2.10 | 20.7% | 1.099 | $29.6M | $510,000 |
| Worse on every condition, not clearly | 163 | 2.44 | 26.5% | 1.055 | $28.6M | $178,000 |
| All other hospitals | 2,171 | 3.26 | 17.1% | 0.996 | $275.0M | $129,000 |

- **Star rating: yes, and more strongly.** The stricter the list, the lower the stars.
- **Ownership: no.** The stricter list is 20.7% for-profit, close to the 17.1% baseline (12 hospitals, where about 10 would be expected). The extra for-profit hospitals were in the borderline group. The for-profit gap in section 2 is real but small, and it does not single out the worst hospitals.
- **Geography: yes.** Florida and Massachusetts (8 each), New York (7), California (6) and New Jersey (5) account for 34 of the 58.

## 5. What the penalties cost

**Data:** CMS's FY 2026 HRRP payment adjustment factor for each hospital (IPPS final rule supplemental file), and the FY 2026 IPPS impact file for each hospital's Medicare cases, case mix and wage index. SQL in `a6_penalty_sizing.sql`; model in `models/marts/fct_hrrp_penalties.sql`.

**Method:** CMS cuts each hospital's base operating DRG payments by its payment adjustment factor, from 0% to the legal maximum of 3%. CMS does not publish base payments per hospital, so they are estimated the way Medicare pays them: cases x case mix index x the FY 2026 standardized amount ($6,752.61), adjusted for local wages. The penalty is the cut times that estimate.

| | Value |
|---|---|
| Hospitals in the FY 2026 program | 2,945 |
| Penalized | 2,304 (78%) |
| Penalized 1% or more | 240 |
| At the 3% maximum | 15 |
| **Estimated total penalty** | **$336 million** |
| Cross-check (cut applied to all 2024 Medicare inpatient payments) | $377 million, an overstatement by design |
| Median penalty, penalized hospitals | $55,000 |

**Checks:** the count of 240 hospitals penalized 1% or more matches the figure published from CMS's FY 2026 data ([Becker's Hospital Review](https://www.beckershospitalreview.com/finance/cms-more-hospitals-to-face-higher-readmission-penalties-in-2026)). The cross-check is about 12% higher, as expected, because total payments include teaching, low-income and outlier add-ons that the penalty does not touch.

**Where the dollars fall:**

| | Hospitals | Penalty | Share of dollars | Average per hospital | Average cut |
|---|---|---|---|---|---|
| Consistently worse (from section 4) | 218 | $58.1M | 17.3% | $267,000 | 0.88% |
| All other hospitals | 2,710 | $278.0M | 82.7% | $103,000 | 0.30% |

All 218 consistently worse hospitals in the payment file are penalized. (3 of the 221 are not in the FY 2026 payment file.) The stricter list of 58 averages a 1.31% cut, about $510,000 each, and carries $29.6 million (8.8%) of the total.

**Ownership:** for-profit hospitals take the largest cuts (0.44% on average, against 0.33% for non-profits), matching section 2. But non-profits pay most of the dollars, $243 million of $336 million, because they are more numerous and larger. A program aimed at the most dollars should not target for-profit hospitals alone.

**Largest single penalties:** AdventHealth Orlando ($6.4M), Baystate Medical Center ($3.4M) and Robert Wood Johnson University Hospital ($2.8M). Seven of the top ten are in the Northeast and mid-Atlantic, consistent with section 3.

**Penalty is not the same as "worse than expected".** CMS penalizes a hospital for a condition when its ratio is above the **median of its peer group** (hospitals with a similar share of low-income patients), not above 1.0. That is why 78% of hospitals are penalized, while 48% of ratios are above 1.0. Average cuts are nearly the same in all five peer groups (0.33% to 0.37%), as the peer grouping intends.

## 6. Over time: FY 2023 to FY 2026

**Data:** the HRRP payment files for FY 2023, FY 2024 and FY 2025, added to FY 2026 (models `fct_hrrp_history` and `agg_hrrp_history_hospitals`; SQL in `a8` to `a10`). A test checks that the history models rebuild FY 2026 exactly as the current models do.

**The overlap matters.** Each year's ratio covers three years of discharges, so neighbouring years share two thirds of their data:

| Program year | Discharges measured |
|---|---|
| FY 2023 | Jul 2018 to Jun 2021 (minus Jan to Jun 2020) |
| FY 2024 | Jul 2019 to Jun 2022 (minus Jan to Jun 2020) |
| FY 2025 | Jul 2020 to Jun 2023 |
| FY 2026 | Jul 2021 to Jun 2024 |

**FY 2023 and FY 2026 share no discharges**, so they are the fair before-and-after pair. FY 2023 has no pneumonia (CMS suppressed it because of COVID-19), so comparisons across the two use the other five conditions.

### The program, year by year (`a8`)

| Program year | Hospitals | Penalized | Penalized 1% or more | At 3% cap | Average cut | Consistently worse | Clearly worse |
|---|---|---|---|---|---|---|---|
| FY 2023 | 3,044 | 74.7% | 231 | 17 | 0.32% | 221 | 57 |
| FY 2024 | 3,037 | 77.6% | 227 | 9 | 0.33% | 216 | 51 |
| FY 2025 | 2,980 | 78.6% | 208 | 11 | 0.32% | 214 | 62 |
| FY 2026 | 2,945 | 78.2% | 240 | 15 | 0.34% | 218 | 58 |

The program is stable: about three quarters of hospitals penalized, an average cut of about a third of a percent. **This cannot show whether readmissions fell nationally.** The ratio compares each hospital with what is expected *given national performance*, so its average stays near 1.0 every year (1.000 to 1.006 for every condition and year). It measures relative standing, not national progress.

### Is performance a lasting trait? (`a9`)

| Condition | FY 2023 vs FY 2026 (no shared discharges) | FY 2025 vs FY 2026 (overlapping) |
|---|---|---|
| Heart failure | 0.39 | 0.79 |
| Heart attack | 0.31 | 0.76 |
| COPD | 0.22 | 0.75 |
| Hip/knee replacement | 0.21 | 0.73 |
| Bypass surgery (CABG) | 0.20 | 0.74 |

These are correlations between a hospital's ratio in one period and the next. **Over separate periods they are modest (0.20 to 0.39)**. The overlapping pair looks far steadier (about 0.75), but mostly because it reuses the same discharges. At hospital level, averaging the conditions, the correlation is 0.40, and the slope says **about 40% of a hospital's distance from average carries over three years; the other 60% fades.** Heart failure, the highest-volume condition, is the most persistent.

### Do the worst hospitals improve? (`a10`)

Hospitals picked for looking worst in one period will look better in the next even if nothing changes, because part of what put them at the bottom was luck (regression to the mean). So the test is not "did they improve?" but "did they improve more than a line through all hospitals predicts?" Hospitals with at least 3 conditions reportable in both periods (1,803):

| Group | Hospitals | Ratio FY 2023 | Ratio FY 2026 | Predicted FY 2026 | Actual minus predicted | Still worse on every condition |
|---|---|---|---|---|---|---|
| Clearly worse on every condition in FY 2023 | 48 | 1.112 | 1.044 | 1.047 | -0.003 | 27% |
| Worse on every condition in FY 2023 | 178 | 1.075 | 1.031 | 1.032 | -0.001 | 15% |
| All hospitals | 1,803 | 1.003 | 1.003 | 1.003 | 0 | 7% |

- **The FY 2023 worst hospitals improved, by almost exactly what regression to the mean predicts.** Their ratio fell from 1.112 to 1.044 and their average penalty from 1.23% to 0.89%, but there is no sign they improved faster than chance would make them appear to.
- **They are still worse than average** (1.044 against 1.003), which is the 40% that carries over.
- **Looking back from FY 2026:** of the 58 clearly worse hospitals, the 36 measurable in both periods averaged 1.055 in FY 2023, already worse than average, and 31% were consistently worse then, against 10% of all hospitals.

### Worse in both periods

**32 hospitals were worse than expected on every condition in both FY 2023 and FY 2026.** If the two periods were unrelated, about 17 would be (214 x 166 / 2,058 hospitals measurable in both). Being on the list in two periods with no shared discharges is the steadiest signal in this analysis that a problem is real and lasting. They carry $18.7 million in FY 2026 penalties (about $585,000 each), average 2.1 stars, and 10 of the 32 are for-profit (31%, against 17% overall, though the group is small). In `agg_hospital_readmissions` as `is_consistently_worse_both_periods`.

## Limits

- **Association, not cause.** None of this shows that ownership or location causes readmissions.
- **The ratio adjusts for patients' age and health, not for everything.** Differences in income, housing or support at home are only partly reflected.
- **Penalty dollars are estimates.** They use FY 2024 Medicare fee-for-service volume as a stand-in for FY 2026, and the national standardized amount, so sole community hospitals paid on their own hospital-specific rate are approximated. 14 hospitals missing from the impact file have no dollar estimate (4 of them penalized). Maryland hospitals are exempt from the program and are not included.
- **Small hospitals are excluded.** CMS does not publish ratios below 25 cases, so results describe hospitals with enough volume to measure.
- **Overlapping periods.** Sections 1 to 5 use FY 2026 (July 2021 to June 2024, part of the COVID-19 pandemic). Section 6 compares it with FY 2023, which shares no discharges, but earlier program years overlap and COVID-19 affects both. The ratio is relative, so no section can say whether readmissions fell nationally.
- **The hospital-level average treats each condition equally,** whatever its volume.
- **Confidence intervals use a normal approximation** and treat hospitals as independent. The regression clusters by hospital, so a hospital's conditions are not treated as independent of each other.

## What I would recommend

For a hospital operations or quality team, three practical uses:

1. **Target in three tiers, starting where the evidence is strongest.**
   - **The 32 hospitals worse on every condition in both FY 2023 and FY 2026:** $18.7 million a year in penalties, about $585,000 each, and flagged in two periods with no shared discharges.
   - **Then the 58 clearly worse in FY 2026:** 2% of measured hospitals but 9% of penalty dollars ($30 million a year, about $510,000 each), with chance explaining only about a third of the list.
   - **Then the full 221** ($58 million, 17%), knowing that about half may simply have had an unlucky period.

   Those penalties are a budget for the discharge planning and follow-up calls that reduce readmissions. **Measure any such program against regression to the mean, not against the hospitals' own past.** Hospitals chosen because they were worst will look better three years later with no help at all (section 6). A program has worked only if they beat the predicted line, or a comparable group of untreated hospitals.
2. **Use star rating as an early-warning screen** when no readmission data is at hand, such as for a newly acquired hospital.
3. **Investigate the Northeast and Florida cluster, and the for-profit gap.** The gap is about 2 points, holds after controlling for state, size and patient income, and does not single out the worst hospitals: it is a broad, modest difference. Look into these with data this analysis lacks: discharge planning practices, follow-up appointment rates and patients' social risk.
