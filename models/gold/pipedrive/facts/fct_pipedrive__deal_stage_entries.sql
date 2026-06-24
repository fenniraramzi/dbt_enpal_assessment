{{ config(
    materialized='table',
    tags=['gold', 'pipedrive', 'fact', 'funnel'],
    meta={
        'layer': 'gold',
        'domain': 'pipedrive',
        'grain': 'one deal per first stage reached'
    }
) }}

-- Grain / unique key: one deal per first stage reached; unique key is deal_id + stage_id.
-- This is the clean funnel conversion fact: a deal counts once when it first
-- reaches each stage, even if it later moves backward or re-enters a stage.
-- If I want full movement, I use fct_pipedrive__deal_stage_transitions instead.
with stage_entries as (

    select
        deal_change_event_id,
        deal_id,
        stage_entered_at,
        stage_id
    from {{ ref('slv_pipedrive__deal_stage_first_entries') }}

),

deals as (

    select
        deal_id,
        deal_created_at,
        latest_stage_id,
        max_reached_stage_id
    from {{ ref('dim_pipedrive__deals') }}

),

stages as (

    select
        stage_id,
        stage_name,
        stage_order,
        funnel_step,
        funnel_sort_order
    from {{ ref('dim_pipedrive__stages') }}

)

select
    stage_entries.deal_change_event_id as deal_stage_entry_id,
    stage_entries.deal_id,
    stage_entries.stage_id,
    stages.stage_name,
    stages.stage_order,
    stages.funnel_step,
    stages.funnel_sort_order,
    stage_entries.stage_entered_at,
    stage_entries.stage_entered_at::date as stage_entered_date,
    -- This month is the one used by the monthly funnel report for main stages.
    date_trunc('month', stage_entries.stage_entered_at)::date
        as stage_entered_month,
    deals.deal_created_at,
    case
        when deals.deal_created_at is not null
            then extract(day from stage_entries.stage_entered_at - deals.deal_created_at)::integer
    end as days_from_deal_creation_to_stage,
    -- Latest stage = where the deal currently is in the available history.
    -- Max reached stage = the furthest point the deal ever reached.
    stage_entries.stage_id = deals.latest_stage_id as is_latest_stage,
    stage_entries.stage_id = deals.max_reached_stage_id as is_max_reached_stage
from stage_entries
left join stages
    on stage_entries.stage_id = stages.stage_id
left join deals
    on stage_entries.deal_id = deals.deal_id
