-- Fact: one row per hospital per condition per program year, FY 2023 to FY 2026.
-- Same business rules as fct_readmissions, applied to every year, so years can be compared.
--
-- CMS publishes a ratio, and counts it toward the penalty, only with at least 25 eligible
-- discharges. The payment files also carry ratios for smaller counts, which are kept here but
-- marked is_reportable = false and left out of every flag, matching the public file.

with history as (

    select * from {{ ref('stg_hrrp_history') }}

),

final as (

    select
        history_id,
        fiscal_year,
        facility_id,
        condition,
        payment_adjustment_factor,
        peer_group,
        eligible_discharges,
        excess_readmission_ratio,
        peer_group_median_ratio,
        is_penalized_condition,

        coalesce(eligible_discharges >= 25 and excess_readmission_ratio is not null, false) as is_reportable,

        if(eligible_discharges >= 25, excess_readmission_ratio > 1, null) as is_worse_than_expected,
        if(
            eligible_discharges >= 25, excess_readmission_ratio > {{ var('clearly_worse_ratio_threshold') }}, null
        ) as is_clearly_worse

    from history

)

select * from final
