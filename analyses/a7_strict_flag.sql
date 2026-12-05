-- Q7. Do the patterns from a5 hold for the stricter list (every condition above 1.03)?
-- Compares three groups among hospitals measured on at least 3 conditions: clearly worse on every
-- condition, worse on every condition but not clearly, and everyone else.
select
    case
        when is_consistently_clearly_worse then '1. Clearly worse on every condition (ratio > 1.03)'
        when is_consistently_worse then '2. Worse on every condition, not clearly'
        else '3. All other hospitals'
    end as hospital_group,
    count(*) as hospitals,
    round(avg(hospital_overall_rating), 2) as avg_stars,
    round(100 * avg(cast(ownership_group = 'For-profit' as int64)), 1) as pct_for_profit,
    round(avg(avg_excess_readmission_ratio), 3) as mean_ratio,
    round(sum(est_penalty_dollars) / 1e6, 1) as est_penalty_millions,
    round(avg(est_penalty_dollars), 0) as avg_penalty_dollars,
    round(avg(penalty_pct), 2) as avg_penalty_pct
from {{ ref('agg_hospital_readmissions') }}
where conditions_measured >= 3
group by 1
order by 1
