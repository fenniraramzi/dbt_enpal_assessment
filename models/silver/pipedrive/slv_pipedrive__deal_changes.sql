{{ config(
    materialized='incremental',
    incremental_strategy='append',
    on_schema_change='sync_all_columns',
    tags=['silver', 'pipedrive', 'clean', 'event_stream', 'deal'],
    meta={
        'layer': 'silver',
        'domain': 'pipedrive',
        'grain': 'one deduplicated deal field-change event'
    }
) }}

-- Grain / unique key: one deduplicated deal field-change event; unique key is deal_change_event_id.
-- This is an append-only base event stream. On normal runs, only unseen
-- deterministic event hashes are inserted.
-- This table is not a deals dimension. It is the audit trail of what changed
-- on a deal: creation time, stage, owner, lost reason, etc. The field_key tells
-- me which business event each row represents.
with source as (

    select
        deal_id,
        change_time,
        changed_field_key,
        new_value
    from {{ ref('brz_pipedrive__deal_changes') }}

),

deduplicated as (

    -- deal_changes is the main deal event log. I keep one row per real field-change
    -- event and remove repeated source loads with a deterministic hash key.
    select distinct
        md5(
            concat_ws(
                '||',
                deal_id::text,
                change_time::text,
                changed_field_key,
                new_value
            )
        ) as deal_change_event_id,
        deal_id,
        change_time as event_at,
        changed_field_key as field_key,
        new_value as new_value_raw
    from source

)

select
    deal_change_event_id,
    deal_id,
    event_at,
    -- Examples: add_time = deal creation, stage_id = funnel movement,
    -- user_id = owner assignment, lost_reason = loss reason.
    field_key,
    new_value_raw
from deduplicated
{% if is_incremental() %}
where not exists (
    select 1
    from {{ this }} as existing_events
    where existing_events.deal_change_event_id = deduplicated.deal_change_event_id
)
{% endif %}
