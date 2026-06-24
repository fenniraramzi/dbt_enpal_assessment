{{ config(
    materialized='table',
    tags=['bronze', 'pipedrive', 'source_mirror', 'lookup'],
    meta={
        'layer': 'bronze',
        'domain': 'pipedrive',
        'grain': 'one raw funnel stage'
    }
) }}

-- Grain / key: one raw funnel stage; unique key is stage_id.
select
    stage_id,
    stage_name
from {{ source('postgres_public', 'stages') }}
