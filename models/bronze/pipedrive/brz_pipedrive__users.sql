{{ config(
    materialized='table',
    tags=['bronze', 'pipedrive', 'source_mirror', 'lookup'],
    meta={
        'layer': 'bronze',
        'domain': 'pipedrive',
        'grain': 'one raw user record'
    }
) }}

-- Grain / key: one raw CRM user; unique key is id.
select
    id,
    name,
    email,
    modified
from {{ source('postgres_public', 'users') }}
