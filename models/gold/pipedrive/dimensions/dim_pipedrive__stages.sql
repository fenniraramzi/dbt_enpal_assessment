{{ config(
    materialized='table',
    tags=['gold', 'pipedrive', 'dimension', 'funnel'],
    meta={
        'layer': 'gold',
        'domain': 'pipedrive',
        'grain': 'one funnel stage'
    }
) }}

-- Grain / unique key: one funnel stage; unique key is stage_id.
with stages as (

    select
        stage_id,
        stage_name
    from {{ ref('slv_pipedrive__stages') }}

),

stage_mapping as (

    select
        stage_id::integer as stage_id,
        stage_order::integer as stage_order,
        kpi_name,
        funnel_step,
        funnel_sort_order::integer as funnel_sort_order
    from {{ ref('pipedrive_stage_funnel_mapping') }}

)

select
    stages.stage_id,
    coalesce(stage_mapping.kpi_name, stages.stage_name) as stage_name,
    stage_mapping.stage_order,
    stage_mapping.funnel_step,
    stage_mapping.funnel_sort_order
from stages
left join stage_mapping
    on stages.stage_id = stage_mapping.stage_id
