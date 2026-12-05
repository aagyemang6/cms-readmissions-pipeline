-- Q6. How many dollars do hospitals lose to readmission penalties in FY 2026, and where is it concentrated?
-- One result set per question; run each block on its own.

-- 6a. National total, and how concentrated the penalty is
select
    count(*) as hospitals_in_program,
    countif(is_penalized) as hospitals_penalized,
    countif(penalty_pct >= 1) as hospitals_penalized_1pct_or_more,
    countif(payment_adjustment_factor = 0.97) as hospitals_at_3pct_cap,
    round(sum(est_penalty_dollars) / 1e6, 1) as est_penalty_millions,
    round(sum(penalty_dollars_upper_bound) / 1e6, 1) as upper_bound_millions,
    round(approx_quantiles(if(is_penalized, est_penalty_dollars, null), 2)[offset(1)], 0) as median_penalty_dollars_if_penalized
from {{ ref('fct_hrrp_penalties') }};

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
select facility_name, state, ownership_group, penalty_pct, round(est_penalty_dollars / 1e6, 2) as est_penalty_millions
from {{ ref('agg_hospital_readmissions') }}
where est_penalty_dollars is not null
order by est_penalty_dollars desc
limit 10;
