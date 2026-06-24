{{ config(
    materialized='table',
    tags=['gold', 'pipedrive', 'fact', 'funnel', 'transition'],
    meta={
        'layer': 'gold',
        'domain': 'pipedrive',
        'grain': 'one deal stage episode'
    }
) }}

-- Grain / unique key: one deal stage episode; unique key is deal_stage_transition_id.
-- One row means "the deal was in this from_stage until it moved to to_stage".
-- The last known episode has no to_stage yet, so stage_exited_at is null.
with stage_events as (

    select
        deal_change_event_id,
        deal_id,
        stage_entered_at,
        stage_id
    from {{ ref('slv_pipedrive__deal_stage_events') }}

),

stages as (

    select
        stage_id,
        stage_name,
        stage_order,
        funnel_step,
        funnel_sort_order
    from {{ ref('dim_pipedrive__stages') }}

),

ordered_stage_events as (

    select
        deal_change_event_id,
        deal_id,
        stage_entered_at,
        stage_id,
        lag(stage_id) over (
            partition by deal_id
            order by stage_entered_at, deal_change_event_id
        ) as previous_stage_id
    from stage_events

),

stage_episodes as (

    -- A repeated log for the same consecutive stage is not a real transition.
    -- I collapse it here, but keep genuine re-entry when the deal leaves a
    -- stage and returns to it later.
    select
        deal_change_event_id,
        deal_id,
        stage_entered_at,
        stage_id
    from ordered_stage_events
    where previous_stage_id is null
        or previous_stage_id <> stage_id

),

sequenced as (

    -- This keeps the full stage journey. Each row is one stage episode, and the
    -- lead() columns tell me where the deal went next and how long it stayed.
    select
        stage_episodes.deal_change_event_id,
        stage_episodes.deal_id,
        stage_episodes.stage_entered_at,
        stage_episodes.stage_id,
        lead(stage_episodes.stage_entered_at) over (
            partition by stage_episodes.deal_id
            order by stage_episodes.stage_entered_at, stage_episodes.deal_change_event_id
        ) as next_stage_entered_at,
        lead(stage_episodes.stage_id) over (
            partition by stage_episodes.deal_id
            order by stage_episodes.stage_entered_at, stage_episodes.deal_change_event_id
        ) as next_stage_id,
        row_number() over (
            partition by stage_episodes.deal_id
            order by stage_episodes.stage_entered_at, stage_episodes.deal_change_event_id
        ) as stage_sequence
    from stage_episodes

)

select
    sequenced.deal_change_event_id as deal_stage_transition_id,
    sequenced.deal_id,
    sequenced.stage_sequence,
    sequenced.stage_id as from_stage_id,
    from_stages.stage_name as from_stage_name,
    from_stages.stage_order as from_stage_order,
    from_stages.funnel_step as from_funnel_step,
    from_stages.funnel_sort_order as from_funnel_sort_order,
    sequenced.stage_entered_at as stage_entered_at,
    sequenced.stage_entered_at::date as stage_entered_date,
    date_trunc('month', sequenced.stage_entered_at)::date as stage_entered_month,
    sequenced.next_stage_id as to_stage_id,
    to_stages.stage_name as to_stage_name,
    to_stages.stage_order as to_stage_order,
    to_stages.funnel_step as to_funnel_step,
    to_stages.funnel_sort_order as to_funnel_sort_order,
    sequenced.next_stage_entered_at as stage_exited_at,
    sequenced.next_stage_entered_at::date as stage_exited_date,
    date_trunc('month', sequenced.next_stage_entered_at)::date as stage_exited_month,
    sequenced.next_stage_entered_at is null as is_current_stage_episode,
    -- Backward movement means the deal moved to a lower stage_id next. This is
    -- useful for spotting recycling or regression in the funnel.
    sequenced.next_stage_id is not null
        and sequenced.next_stage_id < sequenced.stage_id as is_backward_movement,
    case
        when sequenced.next_stage_entered_at is not null
            then extract(day from sequenced.next_stage_entered_at - sequenced.stage_entered_at)::integer
    end as days_in_stage
from sequenced
left join stages as from_stages
    on sequenced.stage_id = from_stages.stage_id
left join stages as to_stages
    on sequenced.next_stage_id = to_stages.stage_id
