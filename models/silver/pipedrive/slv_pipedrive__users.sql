{{ config(
    materialized='table',
    tags=['silver', 'pipedrive', 'clean', 'lookup'],
    meta={
        'layer': 'silver',
        'domain': 'pipedrive',
        'grain': 'one user'
    }
) }}

-- Grain / unique key: one CRM user; unique key is user_id.
with source as (

    select
        id,
        name,
        email,
        modified
    from {{ ref('brz_pipedrive__users') }}

),

deduplicated as (

    select distinct
        id as user_id,
        name as user_name,
        email as user_email,
        modified as modified_at
    from source

)

select
    user_id,
    user_name,
    user_email,
    modified_at
from deduplicated
