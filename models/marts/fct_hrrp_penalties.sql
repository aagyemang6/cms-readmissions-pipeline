-- Fact: one row per hospital in the FY 2026 HRRP payment file (2,945 hospitals).
-- Estimates how many dollars each hospital loses to its readmissions penalty in FY 2026.
--
-- How the penalty works: CMS multiplies each base operating DRG payment by the hospital's
-- payment adjustment factor (0.97 to 1.0). So the penalty is
--     (1 - payment adjustment factor) x base operating DRG payments.
--
-- CMS does not publish base operating DRG payments per hospital, so they are estimated the way
-- the IPPS pays them:
--     cases x case mix index x standardized amount x (labor share x wage index + non-labor share x COLA)
-- using FY 2024 Medicare fee-for-service cases and FY 2026 rates from the IPPS final rule impact file.
-- This leaves out sole community hospitals paid on their own hospital-specific rate, and
-- volume changes since FY 2024, so the dollars are an estimate, not CMS's actual figure.

{% set std = var('ipps_fy2026_standardized_amount') %}

with adjustments as (

    select * from {{ ref('stg_hrrp_payment_adjustments') }}

),

impact as (

    select * from {{ ref('stg_ipps_impact') }}

),

inpatient as (

    select * from {{ ref('stg_medicare_inpatient') }}

),

joined as (

    select
        adjustments.facility_id,
        adjustments.payment_adjustment_factor,
        adjustments.dual_proportion,
        adjustments.peer_group,
        adjustments.conditions_penalized,

        impact.facility_id is not null as has_impact_data,
        impact.transfer_adjusted_cases,
        impact.transfer_adjusted_case_mix_index,
        impact.wage_index,
        impact.cost_of_living_adjustment,

        inpatient.total_medicare_payments,

        -- labor share is 66% where the wage index is above 1.0 and 62% otherwise (FY 2026 rule)
        if(
            impact.wage_index > 1, {{ var('ipps_labor_share_high_wage') }}, {{ var('ipps_labor_share_low_wage') }}
        ) as labor_share

    from adjustments
    left join impact using (facility_id)
    left join inpatient using (facility_id)

),

final as (

    select
        facility_id,
        peer_group,
        dual_proportion,
        conditions_penalized,
        payment_adjustment_factor,

        -- the cut as a percent of base payments: 0.9950 becomes 0.50
        round((1 - payment_adjustment_factor) * 100, 2) as penalty_pct,
        payment_adjustment_factor < 1 as is_penalized,
        has_impact_data,

        -- estimated FY 2026 base operating DRG payments, in dollars
        round(
            transfer_adjusted_cases * transfer_adjusted_case_mix_index * {{ std }}
            * (labor_share * wage_index + (1 - labor_share) * cost_of_living_adjustment),
            0
        ) as est_base_drg_payments,

        -- estimated FY 2026 penalty, in dollars
        round(
            (1 - payment_adjustment_factor)
            * transfer_adjusted_cases * transfer_adjusted_case_mix_index * {{ std }}
            * (labor_share * wage_index + (1 - labor_share) * cost_of_living_adjustment),
            0
        ) as est_penalty_dollars,

        -- cross-check: the same cut applied to everything Medicare paid in 2024 (an upper bound,
        -- because total payments include teaching, low-income and outlier add-ons the cut skips)
        round((1 - payment_adjustment_factor) * total_medicare_payments, 0) as penalty_dollars_upper_bound

    from joined

)

select * from final
