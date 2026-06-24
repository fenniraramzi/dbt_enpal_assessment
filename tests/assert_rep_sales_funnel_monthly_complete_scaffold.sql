-- Every reporting month should expose all eleven required funnel steps,
-- including zero-count rows.
select
    month,
    count(*) as funnel_step_count
from {{ ref('rep_sales_funnel_monthly') }}
group by month
having count(*) <> 11
