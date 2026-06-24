{{ config(
    materialized='table',
    tags=['gold', 'pipedrive', 'dimension', 'user'],
    meta={
        'layer': 'gold',
        'domain': 'pipedrive',
        'grain': 'one CRM user'
    }
) }}

-- Grain / unique key: one CRM user; unique key is user_id.
select
    user_id,
    user_name,
    user_email
from {{ ref('slv_pipedrive__users') }}
