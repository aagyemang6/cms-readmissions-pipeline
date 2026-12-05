-- Q8. How have readmission penalties changed from FY 2023 to FY 2026?
-- One result set per question; run each block on its own.
-- Neighbouring years share two of their three years of discharges, so year-to-year changes are smoothed.

-- 8a. Penalties by program year
select
    fiscal_year,
    count(*) as hospitals,
    countif(is_penalized) as penalized,
    round(100 * countif(is_penalized) / count(*), 1) as pct_penalized,
    countif(penalty_pct >= 1) as penalized_1pct_or_more,
    countif(payment_adjustment_factor = 0.97) as at_3pct_cap,
    round(avg(penalty_pct), 3) as avg_penalty_pct,
    countif(is_consistently_worse) as consistently_worse,
    countif(is_consistently_clearly_worse) as consistently_clearly_worse
from {{ ref('agg_hrrp_history_hospitals') }}
group by 1
order by 1;

-- 8b. Average ratio by condition and year (reportable ratios only)
select
    condition,
    fiscal_year,
    count(*) as hospitals,
    round(avg(excess_readmission_ratio), 4) as avg_ratio,
    round(100 * avg(cast(is_worse_than_expected as int64)), 1) as pct_worse_than_expected
from {{ ref('fct_hrrp_history') }}
where is_reportable
group by 1, 2
order by 1, 2;
