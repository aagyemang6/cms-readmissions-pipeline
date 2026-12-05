-- Q9. Is a hospital's readmission performance a stable trait, or mostly noise?
-- FY 2023 and FY 2026 measure entirely different discharges (Jul 2018 - Jun 2021 against
-- Jul 2021 - Jun 2024), so their correlation is a fair test. FY 2025 against FY 2026 shares two
-- of three years, so it is shown only to make the overlap's effect visible.

-- 9a. Correlation of each condition's ratio between program years, per hospital
select
    a.condition,
    count(*) as hospitals,
    round(corr(a.excess_readmission_ratio, b.excess_readmission_ratio), 3) as corr_fy2023_fy2026,
    round(corr(c.excess_readmission_ratio, b.excess_readmission_ratio), 3) as corr_fy2025_fy2026_overlapping
from {{ ref('fct_hrrp_history') }} as a
join {{ ref('fct_hrrp_history') }} as b
on a.facility_id = b.facility_id and a.condition = b.condition and b.fiscal_year = 2026 and b.is_reportable
left join {{ ref('fct_hrrp_history') }} as c
on a.facility_id = c.facility_id and a.condition = c.condition and c.fiscal_year = 2025 and c.is_reportable
where a.fiscal_year = 2023 and a.is_reportable
group by 1
order by 3 desc;

-- 9b. The same at hospital level: the average ratio over the conditions reportable in both years
with paired as (
    select
        a.facility_id,
        count(*) as shared_conditions,
        avg(a.excess_readmission_ratio) as ratio_fy2023,
        avg(b.excess_readmission_ratio) as ratio_fy2026
    from {{ ref('fct_hrrp_history') }} as a
    join {{ ref('fct_hrrp_history') }} as b
    on a.facility_id = b.facility_id and a.condition = b.condition and b.fiscal_year = 2026 and b.is_reportable
    where a.fiscal_year = 2023 and a.is_reportable
    group by 1
    having count(*) >= 3
)

select
    count(*) as hospitals,
    round(corr(ratio_fy2023, ratio_fy2026), 3) as corr_hospital_average,
    -- slope of FY 2026 on FY 2023: how much of a hospital's FY 2023 distance from average carries over
    round(covar_samp(ratio_fy2023, ratio_fy2026) / var_samp(ratio_fy2023), 3) as carryover_slope
from paired;
