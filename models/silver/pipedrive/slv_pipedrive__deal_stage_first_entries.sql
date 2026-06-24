{{ config(
    materialized='table',
    tags=['silver', 'pipedrive', 'event_stream', 'deal', 'funnel'],
    meta={
        'layer': 'silver',
        'domain': 'pipedrive',
        'grain': 'one first stage entry per deal and stage'
    }
) }}

-- Grain / unique key: one first stage entry per deal and stage; unique key is deal_id + stage_id.
with stage_events as (

    select
        deal_change_event_id,
        deal_id,
        stage_entered_at,
        stage_id,
        stage_name
    from {{ ref('slv_pipedrive__deal_stage_events') }}

),

ranked as (

    -- For funnel conversion, reaching a stage is a milestone. If a deal comes
    -- back to the same stage later, I keep that in the transition fact, but the
    -- entry fact should count the first time only.
    select
        deal_change_event_id,
        deal_id,
        stage_entered_at,
        stage_id,
        stage_name,
        row_number() over (
            partition by deal_id, stage_id
            order by stage_entered_at, deal_change_event_id
        ) as stage_entry_rank
    from stage_events

)

select
    deal_change_event_id,
    deal_id,
    stage_entered_at,
    stage_id,
    stage_name
from ranked
where stage_entry_rank = 1
