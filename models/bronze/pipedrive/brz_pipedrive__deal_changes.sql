{{ config(
    materialized='table',
    tags=['bronze', 'pipedrive', 'source_mirror', 'event_stream'],
    meta={
        'layer': 'bronze',
        'domain': 'pipedrive',
        'grain': 'one raw deal field-change record'
    }
) }}

-- Grain / key: one raw deal change record; duplicate loads are preserved in bronze.
-- The silver event key is derived from deal_id, change_time, changed_field_key, and new_value.
select
    deal_id,
    change_time,
    changed_field_key,
    new_value
from {{ source('postgres_public', 'deal_changes') }}
