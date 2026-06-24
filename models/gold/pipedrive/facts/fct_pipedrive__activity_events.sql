{{ config(
    materialized='table',
    tags=['gold', 'pipedrive', 'fact', 'activity'],
    meta={
        'layer': 'gold',
        'domain': 'pipedrive',
        'grain': 'one activity event'
    }
) }}

-- Grain / unique key: one deduplicated CRM activity event; unique key is
-- activity_event_id.
-- This is the broad activity fact: scheduled calls/tasks, their due date,
-- assignee and done flag. It is not limited to completed activities.
-- is_done = false does not mean "not a fact". It means the activity exists in
-- CRM but is not marked completed. due_at is the scheduled time, not necessarily
-- the actual completion time.
with activity_events as (

    select
        activity_event_id,
        activity_id,
        deal_id as activity_deal_id,
        activity_type_key,
        activity_type_name,
        assigned_user_id,
        assigned_user_name,
        assigned_user_email,
        is_done,
        due_at
    from {{ ref('slv_pipedrive__activity_events') }}

),

activity_types as (

    select
        activity_type_key,
        funnel_sub_step,
        funnel_sort_order
    from {{ ref('dim_pipedrive__activity_types') }}

)

select
    activity_events.activity_event_id,
    activity_events.activity_id,
    -- This deal ID comes from the activity source. Its overlap with deal_changes
    -- is weak in the sample, so I do not force a relationship to the deal mart.
    activity_events.activity_deal_id,
    activity_events.activity_type_key,
    activity_events.activity_type_name,
    activity_types.funnel_sub_step,
    activity_types.funnel_sort_order,
    activity_events.assigned_user_id,
    activity_events.assigned_user_name,
    activity_events.assigned_user_email,
    activity_events.is_done,
    activity_events.due_at as activity_due_at,
    activity_events.due_at::date as activity_due_date,
    date_trunc('month', activity_events.due_at)::date as activity_due_month,
    -- Only Sales Call 1 and Sales Call 2 are funnel sub-steps. Other activity
    -- types remain available here for broader self-service activity analysis.
    activity_types.funnel_sub_step is not null as is_sales_funnel_activity
from activity_events
left join activity_types
    on activity_events.activity_type_key = activity_types.activity_type_key
