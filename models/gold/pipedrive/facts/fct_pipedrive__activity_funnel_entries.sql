{{ config(
    materialized='table',
    tags=['gold', 'pipedrive', 'fact', 'funnel', 'activity'],
    meta={
        'layer': 'gold',
        'domain': 'pipedrive',
        'grain': 'one activity deal per sales-call funnel step'
    }
) }}

-- Grain / unique key: one activity deal per sales-call funnel step; unique key is activity_deal_id + activity_type_key.
-- If a deal has multiple activities for the same sales-call step, the earliest due activity represents the funnel entry.
-- I keep user attribution out of this compressed fact because it would only be
-- the assignee on the selected scheduled activity, not a clean sales-owner metric.
-- This is not "all activities". It is only the activity-based funnel milestones:
-- Sales Call 1 and Sales Call 2.
with activity_events as (

    select
        activity_event_id,
        activity_id,
        deal_id,
        activity_type_key,
        activity_type_name,
        is_done,
        due_at
    from {{ ref('slv_pipedrive__activity_events') }}
    -- meeting = Sales Call 1, sc_2 = Sales Call 2. Follow-up and after-close
    -- calls stay in fct_pipedrive__activity_events, but not in this funnel fact.
    where activity_type_key in ('meeting', 'sc_2')

),

activity_types as (

    select
        activity_type_key,
        funnel_sub_step,
        funnel_sort_order
    from {{ ref('dim_pipedrive__activity_types') }}

),

ranked as (

    select
        activity_events.activity_event_id,
        activity_events.activity_id,
        activity_events.deal_id as activity_deal_id,
        activity_events.activity_type_key,
        activity_events.activity_type_name,
        activity_types.funnel_sub_step,
        activity_types.funnel_sort_order,
        activity_events.is_done,
        activity_events.due_at,
        -- The report should answer "when did this activity deal reach this
        -- sales-call step?" If there are repeated/rescheduled activities for the
        -- same step, I use the earliest due activity as the funnel entry.
        row_number() over (
            partition by activity_events.deal_id, activity_events.activity_type_key
            order by activity_events.due_at, activity_events.activity_event_id
        ) as activity_funnel_entry_rank
    from activity_events
    left join activity_types
        on activity_events.activity_type_key = activity_types.activity_type_key

)

select
    md5(
        concat_ws(
            '||',
            activity_deal_id::text,
            activity_type_key
        )
    ) as activity_funnel_entry_id,
    activity_id,
    activity_deal_id,
    activity_type_key,
    activity_type_name,
    funnel_sub_step,
    funnel_sort_order,
    -- Done flag for the selected representative activity.
    is_done as is_activity_done,
    due_at as activity_due_at,
    due_at::date as activity_due_date,
    date_trunc('month', due_at)::date as activity_due_month
from ranked
where activity_funnel_entry_rank = 1
