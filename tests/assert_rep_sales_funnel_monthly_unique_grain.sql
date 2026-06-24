-- The required report must stay at one row per month and funnel KPI.
select
    month,
    kpi_name,
    funnel_step,
    count(*) as row_count
from {{ ref('rep_sales_funnel_monthly') }}
group by
    month,
    kpi_name,
    funnel_step
having count(*) > 1
