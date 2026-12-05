-- Staging model: one row per IPPS hospital in the FY 2026 final rule impact file (same grain as the raw table).
-- Job: keep the fields needed to estimate base operating DRG payments, renamed and typed.
-- No joins and no business logic here.

with source as (

    select * from {{ source('cms_raw', 'ipps_impact_file') }}

),

cleaned as (

    select
        provider_number as facility_id,
        name as facility_name,

        -- FY 2026 wage index and the Alaska/Hawaii cost of living adjustment (1 elsewhere)
        safe_cast(fy_2026_wage_index as float64) as wage_index,
        coalesce(safe_cast(cost_of_living_adjustment as float64), 1) as cost_of_living_adjustment,

        -- Medicare fee-for-service volume and case mix (FY 2024 MedPAR, FY 2026 grouper V43)
        safe_cast(bills as int64) as medicare_cases,
        safe_cast(caseta43 as float64) as transfer_adjusted_cases,
        safe_cast(tacmiv43 as float64) as transfer_adjusted_case_mix_index,

        safe_cast(beds as int64) as beds,
        provider_type,
        ownership_control_type

    from source

)

select * from cleaned
