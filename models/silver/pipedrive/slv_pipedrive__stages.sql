{{ config(
    materialized='table',
    tags=['silver', 'pipedrive', 'clean', 'lookup', 'funnel'],
    meta={
        'layer': 'silver',
        'domain': 'pipedrive',
        'grain': 'one funnel stage'
    }
) }}

-- Grain / unique key: one funnel stage; unique key is stage_id.
with source as (

    select
        stage_id,
        stage_name
    from {{ ref('brz_pipedrive__stages') }}

),

deduplicated as (

    select distinct
        stage_id,
        stage_name
    from source

)

select
    stage_id,
    stage_name
from deduplicated
