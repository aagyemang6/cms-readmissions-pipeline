-- Staging model: one row per hospital in Medicare Inpatient Hospitals - by Provider, 2024
-- (same grain as the raw table).
-- Job: keep total Medicare inpatient payments and discharges, renamed and typed.
-- Used only as a cross-check on the base payment estimate in fct_hrrp_penalties.

with source as (

    select * from {{ source('cms_raw', 'medicare_inpatient_by_provider') }}

),

cleaned as (

    select
        rndrng_prvdr_ccn as facility_id,
        safe_cast(tot_dschrgs as int64) as medicare_discharges,
        -- everything Medicare paid, including teaching, low-income and outlier add-ons
        safe_cast(tot_mdcr_pymt_amt as float64) as total_medicare_payments

    from source

)

select * from cleaned
