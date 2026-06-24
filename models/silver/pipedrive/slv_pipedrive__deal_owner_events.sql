{{ config(
    materialized='table',
    tags=['silver', 'pipedrive', 'event_stream', 'deal'],
    meta={
        'layer': 'silver',
        'domain': 'pipedrive',
        'grain': 'one deal owner-change event'
    }
) }}

-- Grain / unique key: one deal owner-change event; unique key is deal_change_event_id.
with deal_changes as (

    select
        deal_change_event_id,
        deal_id,
        event_at,
        field_key,
        new_value_raw
    from {{ ref('slv_pipedrive__deal_changes') }}
    where field_key = 'user_id'

),

users as (

    select
        user_id,
        user_name,
        user_email
    from {{ ref('slv_pipedrive__users') }}

)

select
    deal_changes.deal_change_event_id,
    deal_changes.deal_id,
    deal_changes.event_at,
    deal_changes.new_value_raw::integer as owner_user_id,
    users.user_name as owner_user_name,
    users.user_email as owner_user_email
from deal_changes
left join users
    on deal_changes.new_value_raw::integer = users.user_id
