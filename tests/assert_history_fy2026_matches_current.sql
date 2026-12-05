-- The history models rebuild FY 2026 from the payment file; the current models build it from the
-- public file. For every hospital in both, the ratios and both consistently-worse flags must agree.
-- Returns hospitals where they differ.
select
    h.facility_id,
    h.avg_excess_readmission_ratio as history_ratio,
    c.avg_excess_readmission_ratio as current_ratio,
    h.is_consistently_worse as history_worse,
    c.is_consistently_worse as current_worse,
    h.is_consistently_clearly_worse as history_clearly_worse,
    c.is_consistently_clearly_worse as current_clearly_worse
from {{ ref('agg_hrrp_history_hospitals') }} as h
join {{ ref('agg_hospital_readmissions') }} as c using (facility_id)
where
    h.fiscal_year = 2026
    and (
        h.conditions_measured != c.conditions_measured
        -- both ratios are rounded to 4 places, so allow for rounding
        or abs(coalesce(h.avg_excess_readmission_ratio, 0) - coalesce(c.avg_excess_readmission_ratio, 0)) > 0.00015
        or h.is_consistently_worse != c.is_consistently_worse
        or h.is_consistently_clearly_worse != c.is_consistently_clearly_worse
    )
