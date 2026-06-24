{{ config(
    materialized='table',
    tags=['silver', 'pipedrive', 'event_stream', 'deal'],
    meta={
        'layer': 'silver',
        'domain': 'pipedrive',
        'grain': 'one deal creation event per deal'
    }
) }}

-- Grain / unique key: one canonical deal creation event per deal; unique key is deal_id.
-- add_time is the best available creation signal in the deal_changes log. It
-- behaves like deal creation, but I still keep the count in silver because a few
-- deals have more than one add_time event and that should stay visible to us.
with deal_changes as (

    select
        deal_id,
        event_at,
        field_key,
        new_value_raw
    from {{ ref('slv_pipedrive__deal_changes') }}
    where field_key = 'add_time'

),

created_events as (

    -- A few deals have more than one add_time event in the sample. I use the
    -- earliest creation timestamp as the canonical one and leave the anomaly to
    -- a warning test instead of exposing noisy technical fields in gold.
    select
        deal_id,
        min(new_value_raw::timestamp) as deal_created_at,
        min(event_at) as first_recorded_at,
        count(*) as add_time_event_count
    from deal_changes
    group by deal_id

)

select
    deal_id,
    deal_created_at,
    first_recorded_at,
    add_time_event_count
from created_events
