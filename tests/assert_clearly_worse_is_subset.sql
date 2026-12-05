-- Every hospital that is consistently clearly worse (all ratios above 1.03) must also be
-- consistently worse (all ratios above 1.0). Returns hospitals that break the rule.
select facility_id
from {{ ref('agg_hospital_readmissions') }}
where is_consistently_clearly_worse and not is_consistently_worse
