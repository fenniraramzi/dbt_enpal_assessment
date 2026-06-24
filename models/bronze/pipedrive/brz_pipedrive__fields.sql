{{ config(
    materialized='table',
    tags=['bronze', 'pipedrive', 'source_mirror', 'metadata'],
    meta={
        'layer': 'bronze',
        'domain': 'pipedrive',
        'grain': 'one raw deal field metadata record'
    }
) }}

-- Grain / key: one raw field metadata record; source key is id, with field_key as the business key.
select
    id,
    field_key,
    name,
    field_value_options
from {{ source('postgres_public', 'fields') }}
