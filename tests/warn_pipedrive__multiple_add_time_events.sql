{{ config(severity='warn') }}

-- I want this visible during dbt build, but not as a gold-layer stakeholder field.
-- Multiple add_time events are a source quality issue, not a reporting metric.
select
    deal_id,
    deal_created_at,
    first_recorded_at,
    add_time_event_count
from {{ ref('slv_pipedrive__deal_created_events') }}
where add_time_event_count > 1
