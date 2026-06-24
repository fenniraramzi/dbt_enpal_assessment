{{ config(
    materialized='table',
    tags=['bronze', 'pipedrive', 'source_mirror', 'lookup'],
    meta={
        'layer': 'bronze',
        'domain': 'pipedrive',
        'grain': 'one raw activity type'
    }
) }}

-- Grain / key: one raw activity type; source key is id, with type as the business key.
select
    id,
    name,
    active,
    type
from {{ source('postgres_public', 'activity_types') }}
