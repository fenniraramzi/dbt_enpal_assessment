{{ config(
    materialized='table',
    tags=['bronze', 'pipedrive', 'source_mirror'],
    meta={
        'layer': 'bronze',
        'domain': 'pipedrive',
        'grain': 'one raw activity record'
    }
) }}

-- Grain / key: one raw activity record; activity_id alone is not unique in this extract.
select
    activity_id,
    type,
    assigned_to_user,
    deal_id,
    done,
    due_to
from {{ source('postgres_public', 'activity') }}
