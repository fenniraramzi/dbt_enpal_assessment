{{ config(
    materialized='table',
    tags=['silver', 'pipedrive', 'event_stream', 'deal', 'funnel'],
    meta={
        'layer': 'silver',
        'domain': 'pipedrive',
        'grain': 'one deal stage-change event'
    }
) }}

-- Grain / unique key: one deal stage-change event; unique key is deal_change_event_id.
-- This is the subset of deal_changes where field_key = stage_id. One row means
-- "this deal entered this stage at this time"; it is not related to activities.
with deal_changes as (

    select
        deal_change_event_id,
        deal_id,
        event_at,
        field_key,
        new_value_raw
    from {{ ref('slv_pipedrive__deal_changes') }}
    where field_key = 'stage_id'

),

stages as (

    select
        stage_id,
        stage_name
    from {{ ref('slv_pipedrive__stages') }}

)

select
    deal_changes.deal_change_event_id,
    deal_changes.deal_id,
    deal_changes.event_at as stage_entered_at,
    -- new_value_raw stores the new stage as text in the source event log.
    -- I cast it here so downstream models can join to the stage dimension.
    deal_changes.new_value_raw::integer as stage_id,
    stages.stage_name
from deal_changes
left join stages
    on deal_changes.new_value_raw::integer = stages.stage_id
