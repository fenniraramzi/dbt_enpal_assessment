{{ config(
    materialized='table',
    tags=['silver', 'pipedrive', 'clean', 'lookup'],
    meta={
        'layer': 'silver',
        'domain': 'pipedrive',
        'grain': 'one activity type'
    }
) }}

-- Grain / unique key: one activity type; unique key is activity_type_id.
with source as (

    select
        id,
        type,
        name,
        active
    from {{ ref('brz_pipedrive__activity_types') }}

),

deduplicated as (

    select distinct
        id as activity_type_id,
        type as activity_type_key,
        name as activity_type_name,
        active = 'Yes' as is_active
    from source

)

select
    activity_type_id,
    activity_type_key,
    activity_type_name,
    is_active
from deduplicated
