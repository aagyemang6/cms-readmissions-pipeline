-- Q6. How many dollars do hospitals lose to readmission penalties in FY 2026, and where is it concentrated?
-- One result set per question; run each block on its own.

-- 6a. National total, and how concentrated the penalty is.
-- The median is exact (percentile_cont), not approx_quantiles, which can differ from run to run.
with penalized_median as (
    select distinct percentile_cont(est_penalty_dollars, 0.5) over () as median_penalty_dollars_if_penalized
    from {{ ref('fct_hrrp_penalties') }}
    where is_penalized and est_penalty_dollars is not null
)

select
    count(*) as hospitals_in_program,
    countif(p.is_penalized) as hospitals_penalized,
    countif(p.penalty_pct >= 1) as hospitals_penalized_1pct_or_more,
    countif(p.payment_adjustment_factor = 0.97) as hospitals_at_3pct_cap,
    round(sum(p.est_penalty_dollars) / 1e6, 1) as est_penalty_millions,
    round(sum(p.penalty_dollars_upper_bound) / 1e6, 1) as upper_bound_millions,
    round(any_value(m.median_penalty_dollars_if_penalized), 0) as median_penalty_dollars_if_penalized
from {{ ref('fct_hrrp_penalties') }} as p
cross join penalized_median as m;

-- 6b. The 221 consistently worse hospitals: what share of the dollars are theirs?
select
    coalesce(is_consistently_worse, false) as is_consistently_worse,
    count(*) as hospitals,
    round(sum(est_penalty_dollars) / 1e6, 1) as est_penalty_millions,
    round(100 * sum(est_penalty_dollars) / sum(sum(est_penalty_dollars)) over (), 1) as pct_of_all_penalty_dollars,
    round(avg(est_penalty_dollars), 0) as avg_penalty_dollars,
    round(avg(penalty_pct), 2) as avg_penalty_pct
from {{ ref('agg_hospital_readmissions') }}
where est_penalty_dollars is not null
group by 1;

-- 6c. Penalty dollars by ownership
select
    ownership_group,
    count(*) as hospitals,
    round(sum(est_penalty_dollars) / 1e6, 1) as est_penalty_millions,
    round(avg(penalty_pct), 2) as avg_penalty_pct
from {{ ref('agg_hospital_readmissions') }}
where est_penalty_dollars is not null
group by 1
order by 3 desc;

-- 6d. The 10 hospitals with the largest estimated penalties
select
    facility_name,
    state,
    ownership_group,
    penalty_pct,
    round(est_penalty_dollars / 1e6, 2) as est_penalty_millions
from {{ ref('agg_hospital_readmissions') }}
where est_penalty_dollars is not null
-- sorts on the unrounded value, which is not a selected column, so it cannot be referenced by position
order by est_penalty_dollars desc  -- noqa: AM06
limit 10;
