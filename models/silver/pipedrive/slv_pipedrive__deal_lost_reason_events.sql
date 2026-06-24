{{ config(
    materialized='table',
    tags=['silver', 'pipedrive', 'event_stream', 'deal'],
    meta={
        'layer': 'silver',
        'domain': 'pipedrive',
        'grain': 'one deal lost-reason event'
    }
) }}

-- Grain / unique key: one deal lost-reason event; unique key is deal_change_event_id.
with deal_changes as (

    select
        deal_change_event_id,
        deal_id,
        event_at,
        field_key,
        new_value_raw
    from {{ ref('slv_pipedrive__deal_changes') }}
    where field_key = 'lost_reason'

),

lost_reason_options as (

    select
        (option_value ->> 'id')::integer as lost_reason_id,
        option_value ->> 'label' as lost_reason
    from {{ ref('slv_pipedrive__fields') }} as fields
    cross join lateral jsonb_array_elements(field_value_options) as option(option_value)
    where field_key = 'lost_reason'

)

select
    deal_changes.deal_change_event_id,
    deal_changes.deal_id,
    deal_changes.event_at,
    deal_changes.new_value_raw::integer as lost_reason_id,
    lost_reason_options.lost_reason
from deal_changes
left join lost_reason_options
    on deal_changes.new_value_raw::integer = lost_reason_options.lost_reason_id
