-- Staging model: one row per hospital in the FY 2026 HRRP payment file (same grain as the raw table).
-- Job: rename columns, convert text to real types, and drop the source file's footer row.
-- No joins and no business logic here.

with source as (

    select * from {{ source('cms_raw', 'hrrp_payment_adjustments') }}

),

cleaned as (

    select
        -- key: text, for the leading zero
        hospital_ccn as facility_id,

        -- the payment adjustment factor: 0.97 (3% cut, the maximum) to 1.0 (no cut)
        safe_cast(payment_adjustment_factor as float64) as payment_adjustment_factor,

        -- share of stays for patients eligible for both Medicare and full Medicaid,
        -- and the peer group (quintile of that share) the hospital is compared within
        safe_cast(dual_proportion as float64) as dual_proportion,
        safe_cast(peer_group_assignment as int64) as peer_group,

        -- number of the six conditions where the hospital is above its peer group median
        -- (the conditions that drive its penalty)
        (
            cast(penalty_indicator_for_ami = 'Y' as int64)
            + cast(penalty_indicator_for_copd = 'Y' as int64)
            + cast(penalty_indicator_for_hf = 'Y' as int64)
            + cast(penalty_indicator_for_pneumonia = 'Y' as int64)
            + cast(penalty_indicator_for_cabg = 'Y' as int64)
            + cast(penalty_indicator_for_tha_tka = 'Y' as int64)
        ) as conditions_penalized

    from source
    -- the file ends with an "End of worksheet" line; real rows have a 6-digit CCN
    where regexp_contains(hospital_ccn, r'^\d{6}$')

)

select * from cleaned
