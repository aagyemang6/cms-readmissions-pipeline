-- Aggregate: one row per hospital per program year, FY 2023 to FY 2026.
-- The same hospital-level flags as agg_hospital_readmissions, for every year, plus the penalty.
-- FY 2023 has five conditions (no pneumonia), so its counts are out of five, not six.

with facts as (

    select * from {{ ref('fct_hrrp_history') }}

),

per_hospital_year as (

    select
        fiscal_year,
        facility_id,
        any_value(payment_adjustment_factor) as payment_adjustment_factor,
        any_value(peer_group) as peer_group,

        countif(is_reportable) as conditions_measured,
        countif(is_worse_than_expected) as conditions_worse_than_expected,
        countif(is_clearly_worse) as conditions_clearly_worse,
        round(avg(if(is_reportable, excess_readmission_ratio, null)), 4) as avg_excess_readmission_ratio

    from facts
    group by fiscal_year, facility_id

)

select
    concat(cast(fiscal_year as string), '-', facility_id) as hospital_year_id,
    *,
    round((1 - payment_adjustment_factor) * 100, 2) as penalty_pct,
    payment_adjustment_factor < 1 as is_penalized,

    conditions_measured >= 3
        and conditions_worse_than_expected = conditions_measured as is_consistently_worse,
    conditions_measured >= 3
        and conditions_clearly_worse = conditions_measured as is_consistently_clearly_worse

from per_hospital_year
