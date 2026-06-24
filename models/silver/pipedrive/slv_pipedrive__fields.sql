{{ config(
    materialized='table',
    tags=['silver', 'pipedrive', 'clean', 'metadata'],
    meta={
        'layer': 'silver',
        'domain': 'pipedrive',
        'grain': 'one deal field metadata record'
    }
) }}

-- Grain / unique key: one deal field metadata record; unique key is field_id.
with source as (

    select
        id,
        field_key,
        name,
        field_value_options
    from {{ ref('brz_pipedrive__fields') }}

),

deduplicated as (

    select distinct
        id as field_id,
        field_key,
        name as field_name,
        field_value_options
    from source

)

select
    field_id,
    field_key,
    field_name,
    field_value_options
from deduplicated
