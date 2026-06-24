{{ config(
    materialized='table',
    tags=['gold', 'pipedrive', 'dimension', 'deal'],
    meta={
        'layer': 'gold',
        'domain': 'pipedrive',
        'grain': 'one deal'
    }
) }}

-- Grain / unique key: one CRM deal/opportunity; unique key is deal_id.
-- This is the stakeholder-friendly deal dimension: one row per opportunity with
-- current/latest state. The full event history stays in the facts and silver.
with deals as (

    select distinct deal_id
    from {{ ref('slv_pipedrive__deal_changes') }}

),

created_events as (

    select
        deal_id,
        deal_created_at
    from {{ ref('slv_pipedrive__deal_created_events') }}

),

stage_events as (

    select
        deal_change_event_id,
        deal_id,
        stage_entered_at,
        stage_id
    from {{ ref('slv_pipedrive__deal_stage_events') }}

),

latest_stage as (

    -- This dimension is a current deal picture, not SCD2. For a future owner-
    -- as-of analysis I would add history, but for this assessment I kept gold
    -- simple and stakeholder-readable.
    select
        deal_id,
        stage_id,
        stage_entered_at
    from (
        select
            deal_change_event_id,
            deal_id,
            stage_entered_at,
            stage_id,
            row_number() over (
                partition by deal_id
                order by stage_entered_at desc, stage_id desc, deal_change_event_id desc
            ) as stage_rank
        from stage_events
    ) ranked
    where stage_rank = 1

),

stages as (

    select
        stage_id,
        stage_name
    from {{ ref('dim_pipedrive__stages') }}

),

max_reached_stage as (

    -- Max reached stage is useful for funnel leakage questions: where did the
    -- deal get to at its best point, regardless of the latest/current stage.
    select
        max_stage.deal_id,
        max_stage.stage_id,
        stages.stage_name
    from (
        select
            deal_id,
            max(stage_id) as stage_id
        from stage_events
        group by deal_id
    ) as max_stage
    left join stages
        on max_stage.stage_id = stages.stage_id

),

latest_owner as (

    -- Current owner attribution lives here. I do not use this as historical
    -- owner-at-event attribution because that would need an SCD/history model.
    select
        deal_id,
        owner_user_id,
        owner_user_name,
        owner_user_email,
        event_at as owner_assigned_at
    from (
        select
            deal_change_event_id,
            deal_id,
            event_at,
            owner_user_id,
            owner_user_name,
            owner_user_email,
            row_number() over (
                partition by deal_id
                order by event_at desc, deal_change_event_id desc
            ) as owner_rank
        from {{ ref('slv_pipedrive__deal_owner_events') }}
    ) ranked
    where owner_rank = 1

),

latest_lost_reason as (

    select
        deal_id,
        lost_reason,
        event_at as lost_reason_recorded_at
    from (
        select
            deal_change_event_id,
            deal_id,
            event_at,
            lost_reason,
            row_number() over (
                partition by deal_id
                order by event_at desc, deal_change_event_id desc
            ) as lost_reason_rank
        from {{ ref('slv_pipedrive__deal_lost_reason_events') }}
    ) ranked
    where lost_reason_rank = 1

)

select
    deals.deal_id,
    created_events.deal_created_at,
    date_trunc('month', created_events.deal_created_at)::date as deal_created_month,

    latest_stage.stage_id as latest_stage_id,
    -- The stage dimension is the single source of truth for business labels.
    latest_stage_details.stage_name as latest_stage_name,
    latest_stage.stage_entered_at as latest_stage_entered_at,

    max_reached_stage.stage_id as max_reached_stage_id,
    max_reached_stage.stage_name as max_reached_stage_name,

    latest_owner.owner_user_id,
    latest_owner.owner_user_name,
    latest_owner.owner_user_email,
    latest_owner.owner_assigned_at,

    latest_lost_reason.lost_reason,
    latest_lost_reason.lost_reason_recorded_at,
    latest_lost_reason.deal_id is not null as has_lost_reason
from deals
left join created_events
    on deals.deal_id = created_events.deal_id
left join latest_stage
    on deals.deal_id = latest_stage.deal_id
left join stages as latest_stage_details
    on latest_stage.stage_id = latest_stage_details.stage_id
left join max_reached_stage
    on deals.deal_id = max_reached_stage.deal_id
left join latest_owner
    on deals.deal_id = latest_owner.deal_id
left join latest_lost_reason
    on deals.deal_id = latest_lost_reason.deal_id
