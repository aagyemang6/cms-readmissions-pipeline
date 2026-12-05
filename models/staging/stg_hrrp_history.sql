-- Staging model: one row per hospital per condition per program year, FY 2023 to FY 2026.
-- Job: stack the four HRRP payment files and turn each file's six condition column groups into rows.
-- No business logic here beyond typing.
--
-- Each program year measures three years of discharges, so neighbouring years overlap:
--   FY 2023: Jul 2018 - Jun 2021 (minus Jan - Jun 2020)    FY 2025: Jul 2020 - Jun 2023
--   FY 2024: Jul 2019 - Jun 2022 (minus Jan - Jun 2020)    FY 2026: Jul 2021 - Jun 2024
-- FY 2023 and FY 2026 share no discharges, which makes them the clean before-and-after pair.
-- FY 2023 has no pneumonia rows: CMS suppressed that measure for FY 2023 because of COVID-19.

{% set years = [
    (2023, 'hrrp_payment_adjustments_fy2023'),
    (2024, 'hrrp_payment_adjustments_fy2024'),
    (2025, 'hrrp_payment_adjustments_fy2025'),
    (2026, 'hrrp_payment_adjustments'),
] %}

{% set conditions = [
    ('ami', 'Heart attack'),
    ('copd', 'COPD'),
    ('hf', 'Heart failure'),
    ('pneumonia', 'Pneumonia'),
    ('cabg', 'Bypass surgery (CABG)'),
    ('tha_tka', 'Hip/knee replacement'),
] %}

with stacked as (

    {% for year, table in years %}
        {% for code, name in conditions if not (year == 2023 and code == 'pneumonia') %}
            select
                {{ year }} as fiscal_year,
                hospital_ccn as facility_id,
                '{{ name }}' as condition,

                -- the hospital's overall result for the year (repeated on each of its condition rows)
                safe_cast(payment_adjustment_factor as float64) as payment_adjustment_factor,
                safe_cast(peer_group_assignment as int64) as peer_group,

                -- counts above 999 are written with a thousands separator, such as '1,218'
                safe_cast(
                    replace(number_of_eligible_discharges_for_{{ code }}, ',', '') as int64
                ) as eligible_discharges,
                safe_cast(err_for_{{ code }} as float64) as excess_readmission_ratio,
                safe_cast(peer_group_median_err_for_{{ code }} as float64) as peer_group_median_ratio,
                penalty_indicator_for_{{ code }} = 'Y' as is_penalized_condition

            from {{ source('cms_raw', table) }}
            -- skip footer and blank lines: real rows have a 6-digit CCN
            where regexp_contains(hospital_ccn, r'^\d{6}$')
            {% if not loop.last %}union all{% endif %}
        {% endfor %}
        {% if not loop.last %}union all{% endif %}
    {% endfor %}

)

select
    concat(cast(fiscal_year as string), '-', facility_id, '-', condition) as history_id,
    *
from stacked
