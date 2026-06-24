-- Consecutive duplicate stage logs should be collapsed before the movement fact.
select
    deal_stage_transition_id,
    deal_id,
    from_stage_id,
    to_stage_id
from {{ ref('fct_pipedrive__deal_stage_transitions') }}
where from_stage_id = to_stage_id
