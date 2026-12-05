-- Q10. Do the worst hospitals improve, and by more than regression to the mean?
--
-- Hospitals picked because they look worst in one period will look better in the next partly by
-- chance alone: some of what put them at the bottom was luck that does not repeat. So "they
-- improved" proves little. Instead, compare each group's actual FY 2026 average with what a straight
-- line through ALL hospitals' FY 2023 -> FY 2026 averages predicts for it. If the group lands near the
-- prediction, its improvement is what chance would produce; if well below it, the group improved more.
--
-- Averages use only conditions reportable in both FY 2023 and FY 2026 (so never pneumonia), and
-- hospitals with at least 3 such conditions. FY 2023 and FY 2026 share no discharges.

with paired as (
    select
        a.facility_id,
        avg(a.excess_readmission_ratio) as ratio_fy2023,
        avg(b.excess_readmission_ratio) as ratio_fy2026
    from {{ ref('fct_hrrp_history') }} as a
    join {{ ref('fct_hrrp_history') }} as b
    on a.facility_id = b.facility_id and a.condition = b.condition and b.fiscal_year = 2026 and b.is_reportable
    where a.fiscal_year = 2023 and a.is_reportable
    group by 1
    having count(*) >= 3
),

line as (
    -- least squares line through every hospital: ratio_fy2026 = intercept + slope x ratio_fy2023
    select
        covar_samp(ratio_fy2023, ratio_fy2026) / var_samp(ratio_fy2023) as slope,
        avg(ratio_fy2026)
        - covar_samp(ratio_fy2023, ratio_fy2026) / var_samp(ratio_fy2023) * avg(ratio_fy2023) as intercept
    from paired
),

flags as (
    select
        p.*,
        f23.is_consistently_worse as worse_fy2023,
        f23.is_consistently_clearly_worse as clearly_worse_fy2023,
        f26.is_consistently_worse as worse_fy2026,
        f26.is_consistently_clearly_worse as clearly_worse_fy2026,
        f23.penalty_pct as penalty_pct_fy2023,
        f26.penalty_pct as penalty_pct_fy2026
    from paired as p
    join {{ ref('agg_hrrp_history_hospitals') }} as f23 on p.facility_id = f23.facility_id and f23.fiscal_year = 2023
    join {{ ref('agg_hrrp_history_hospitals') }} as f26 on p.facility_id = f26.facility_id and f26.fiscal_year = 2026
),

hospital_groups as (
    select
        'A. Clearly worse on every condition in FY 2023' as hospital_group,
        *
    from flags
    where clearly_worse_fy2023
    union all
    select
        'B. Worse on every condition in FY 2023' as hospital_group,
        *
    from flags
    where worse_fy2023
    union all
    select
        'C. Clearly worse on every condition in FY 2026' as hospital_group,
        *
    from flags
    where clearly_worse_fy2026
    union all
    select
        'D. Worse on every condition in FY 2026' as hospital_group,
        *
    from flags
    where worse_fy2026
    union all
    select
        'E. All hospitals' as hospital_group,
        *
    from flags
)

select
    g.hospital_group,
    count(*) as hospitals,
    round(avg(g.ratio_fy2023), 4) as avg_ratio_fy2023,
    round(avg(g.ratio_fy2026), 4) as avg_ratio_fy2026,
    -- what the line through all hospitals predicts for this group in FY 2026
    round(avg(line.intercept + line.slope * g.ratio_fy2023), 4) as predicted_fy2026,
    round(
        avg(g.ratio_fy2026) - avg(line.intercept + line.slope * g.ratio_fy2023), 4
    ) as actual_minus_predicted,
    round(100 * avg(cast(g.worse_fy2023 as int64)), 1) as pct_worse_fy2023,
    round(100 * avg(cast(g.worse_fy2026 as int64)), 1) as pct_worse_fy2026,
    round(100 * avg(cast(g.clearly_worse_fy2026 as int64)), 1) as pct_clearly_worse_fy2026,
    round(avg(g.penalty_pct_fy2023), 2) as avg_penalty_pct_fy2023,
    round(avg(g.penalty_pct_fy2026), 2) as avg_penalty_pct_fy2026
from hospital_groups as g
cross join line
group by 1
order by 1;
