-- The HRRP payment adjustment factor is capped by law: no lower than 0.97 (a 3% cut), no higher than 1.0.
-- A penalty can only be zero or positive. Returns rows that break either rule.
select
    facility_id,
    payment_adjustment_factor,
    est_penalty_dollars
from {{ ref('fct_hrrp_penalties') }}
where
    payment_adjustment_factor is null
    or payment_adjustment_factor < 0.97
    or payment_adjustment_factor > 1
    or est_penalty_dollars < 0
