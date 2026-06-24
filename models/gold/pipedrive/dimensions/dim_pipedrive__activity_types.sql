{{ config(
    materialized='table',
    tags=['gold', 'pipedrive', 'dimension', 'activity'],
    meta={
        'layer': 'gold',
        'domain': 'pipedrive',
        'grain': 'one activity type'
    }
) }}

-- Grain / unique key: one activity type; unique key is activity_type_id.
with activity_types as (

    select
        activity_type_id,
        activity_type_key,
        activity_type_name
    from {{ ref('slv_pipedrive__activity_types') }}

),

activity_mapping as (

    -- Only meeting and sc_2 are mapped into the assessment funnel as Sales Call
    -- 1 and Sales Call 2. Other activity types remain operational activities.
    select
        activity_type_key,
        kpi_name,
        funnel_step,
        funnel_sort_order::integer as funnel_sort_order
    from {{ ref('pipedrive_activity_funnel_mapping') }}

)

select
    activity_types.activity_type_id,
    activity_types.activity_type_key,
    coalesce(activity_mapping.kpi_name, activity_types.activity_type_name)
        as activity_type_name,
    activity_mapping.funnel_step as funnel_sub_step,
    activity_mapping.funnel_sort_order
from activity_types
left join activity_mapping
    on activity_types.activity_type_key = activity_mapping.activity_type_key
