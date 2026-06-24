{{ config(
    materialized='table',
    tags=['gold', 'pipedrive', 'reporting', 'funnel'],
    meta={
        'layer': 'gold',
        'domain': 'pipedrive',
        'grain': 'one month and funnel KPI'
    }
) }}

-- Grain / unique key: one month and funnel KPI; unique key is month + kpi_name + funnel_step.
-- The requested funnel is built from two streams:
-- 1. deal stage entries for the main opportunity funnel steps.
-- 2. activity funnel entries for Sales Call 1 and Sales Call 2 sub-steps.
with stage_kpis as (

    select
        stage_entered_month as month,
        stage_name as kpi_name,
        funnel_step,
        -- The upstream fact is already one row per deal and stage.
        count(*) as deals_count
    from {{ ref('fct_pipedrive__deal_stage_entries') }}
    group by 1, 2, 3

),

activity_kpis as (

    select
        activity_due_month as month,
        activity_type_name as kpi_name,
        funnel_sub_step as funnel_step,
        count(*) as deals_count
    from {{ ref('fct_pipedrive__activity_funnel_entries') }}
    group by 1, 2, 3

),

actuals as (

    select
        month,
        kpi_name,
        funnel_step,
        deals_count
    from stage_kpis
    union all
    select
        month,
        kpi_name,
        funnel_step,
        deals_count
    from activity_kpis

),

funnel_steps as (

    select
        funnel_step,
        kpi_name
    from {{ ref('pipedrive_stage_funnel_mapping') }}
    union all
    select
        funnel_step,
        kpi_name
    from {{ ref('pipedrive_activity_funnel_mapping') }}

),

month_bounds as (

    select
        min(month) as min_month,
        max(month) as max_month
    from actuals

),

months as (

    select generate_series(
        month_bounds.min_month,
        month_bounds.max_month,
        interval '1 month'
    )::date as month
    from month_bounds

),

scaffold as (

    -- I scaffold every month and every funnel step so the final report shows
    -- zeros instead of missing rows. This makes BI charts much cleaner.
    select
        months.month,
        funnel_steps.kpi_name,
        funnel_steps.funnel_step
    from months
    cross join funnel_steps

)

select
    scaffold.month,
    scaffold.kpi_name,
    scaffold.funnel_step,
    coalesce(actuals.deals_count, 0)::bigint as deals_count
from scaffold
left join actuals
    on scaffold.month = actuals.month
    and scaffold.kpi_name = actuals.kpi_name
    and scaffold.funnel_step = actuals.funnel_step
