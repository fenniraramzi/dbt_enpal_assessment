{{ config(
    materialized='incremental',
    incremental_strategy='append',
    on_schema_change='sync_all_columns',
    tags=['silver', 'pipedrive', 'clean', 'activity'],
    meta={
        'layer': 'silver',
        'domain': 'pipedrive',
        'grain': 'one deduplicated activity event'
    }
) }}

-- Grain / unique key: one deduplicated activity event; unique key is activity_event_id.
-- This is an append-only base event stream. On normal runs, only unseen
-- deterministic event hashes are inserted.
with source as (

    select
        activity_id,
        type,
        assigned_to_user,
        deal_id,
        done,
        due_to
    from {{ ref('brz_pipedrive__activity') }}

),

deduplicated as (

    -- The raw activity table has repeated loads, so I dedupe on the full activity
    -- event shape instead of trusting activity_id by itself.
    select distinct
        md5(
            concat_ws(
                '||',
                activity_id::text,
                type,
                assigned_to_user::text,
                deal_id::text,
                done::text,
                due_to::text
            )
        ) as activity_event_id,
        activity_id,
        type as activity_type_key,
        assigned_to_user as assigned_user_id,
        deal_id,
        done as is_done,
        due_to as due_at
    from source

)

select
    activity_event_id,
    activity_id,
    activity_type_key,
    assigned_user_id,
    deal_id,
    is_done,
    due_at
from deduplicated
{% if is_incremental() %}
where not exists (
    select 1
    from {{ this }} as existing_events
    where existing_events.activity_event_id = deduplicated.activity_event_id
)
{% endif %}
