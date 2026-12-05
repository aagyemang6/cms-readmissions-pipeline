-- Aggregate: one row per hospital in the readmissions program (3,055 rows).
-- Rolls the six condition rows in fct_readmissions up to a single hospital-level view,
-- joined to the hospital attributes, so the dashboard can rank and compare hospitals directly.

with facts as (

    select * from {{ ref('fct_readmissions') }}

),

hospitals as (

    select * from {{ ref('dim_hospitals') }}

),

penalties as (

    select * from {{ ref('fct_hrrp_penalties') }}

),

fy2023 as (

    -- the same flag three years earlier, from discharges that share nothing with FY 2026
    select
        facility_id,
        is_consistently_worse as is_consistently_worse_fy2023
    from {{ ref('agg_hrrp_history_hospitals') }}
    where fiscal_year = 2023

),

per_hospital as (

    select
        facility_id,
        count(excess_readmission_ratio) as conditions_measured,
        countif(is_worse_than_expected) as conditions_worse_than_expected,
        countif(is_clearly_worse) as conditions_clearly_worse,
        round(avg(excess_readmission_ratio), 4) as avg_excess_readmission_ratio,
        round(max(excess_readmission_ratio), 4) as max_excess_readmission_ratio,

        -- the condition with the highest ratio (NULL if the hospital has no ratios)
        array_agg(
            if(excess_readmission_ratio is null, null, condition)
            ignore nulls
            order by excess_readmission_ratio desc
            limit 1
        )[safe_offset(0)] as worst_condition,

        sum(discharges) as total_discharges
    from facts
    group by facility_id

),

final as (

    select
        per_hospital.facility_id,
        hospitals.facility_name,
        hospitals.city,
        hospitals.state,
        hospitals.ownership_group,
        hospitals.hospital_overall_rating,
        hospitals.has_emergency_services,
        hospitals.is_in_hospital_directory,

        per_hospital.conditions_measured,
        per_hospital.conditions_worse_than_expected,
        per_hospital.conditions_clearly_worse,
        per_hospital.avg_excess_readmission_ratio,
        per_hospital.max_excess_readmission_ratio,
        per_hospital.worst_condition,
        per_hospital.total_discharges,

        -- a hospital with ratios for at least 3 conditions, all worse than expected
        (
            per_hospital.conditions_measured >= 3
            and per_hospital.conditions_worse_than_expected = per_hospital.conditions_measured
        ) as is_consistently_worse,

        -- the stricter version: every measured condition clearly worse (ratio above the threshold).
        -- A subset of is_consistently_worse that chance explains far less of.
        (
            per_hospital.conditions_measured >= 3
            and per_hospital.conditions_clearly_worse = per_hospital.conditions_measured
        ) as is_consistently_clearly_worse,

        -- FY 2026 penalty (NULL for hospitals not in the payment file, such as Maryland's)
        penalties.payment_adjustment_factor,
        penalties.penalty_pct,
        penalties.peer_group,
        penalties.est_penalty_dollars,

        -- worse than expected on every condition in FY 2023 too (NULL if not in the FY 2023 program).
        -- Being flagged in two periods with no shared discharges is much less likely to be luck.
        fy2023.is_consistently_worse_fy2023,
        (
            coalesce(fy2023.is_consistently_worse_fy2023, false)
            and per_hospital.conditions_measured >= 3
            and per_hospital.conditions_worse_than_expected = per_hospital.conditions_measured
        ) as is_consistently_worse_both_periods

    from per_hospital
    inner join hospitals using (facility_id)  -- safe: the relationships test guarantees a match
    left join penalties using (facility_id)
    left join fy2023 using (facility_id)

)

select * from final
