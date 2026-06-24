{{ config(
    materialized='table',
    tags=['silver', 'pipedrive', 'event_stream', 'activity'],
    meta={
        'layer': 'silver',
        'domain': 'pipedrive',
        'grain': 'one enriched activity event'
    }
) }}

-- Grain / unique key: one enriched activity event; unique key is activity_event_id.
with activities as (

    select
        activity_event_id,
        activity_id,
        deal_id,
        activity_type_key,
        assigned_user_id,
        is_done,
        due_at
    from {{ ref('slv_pipedrive__activities') }}

),

activity_types as (

    select
        activity_type_key,
        activity_type_name,
        is_active
    from {{ ref('slv_pipedrive__activity_types') }}

),

users as (

    select
        user_id,
        user_name,
        user_email
    from {{ ref('slv_pipedrive__users') }}

)

select
    activities.activity_event_id,
    activities.activity_id,
    activities.deal_id,
    activities.activity_type_key,
    activity_types.activity_type_name,
    -- This is the current activity-type configuration, useful in silver for diagnostics.
    -- I do not expose it in the gold fact because it is not a historical status.
    activity_types.is_active as is_activity_type_active,
    activities.assigned_user_id,
    users.user_name as assigned_user_name,
    users.user_email as assigned_user_email,
    activities.is_done,
    activities.due_at
from activities
left join activity_types
    on activities.activity_type_key = activity_types.activity_type_key
left join users
    on activities.assigned_user_id = users.user_id
