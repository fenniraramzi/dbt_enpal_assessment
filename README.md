# Pipedrive CRM Datamart

## What I Built

I did not treat the monthly funnel as a one-off SQL query.

I first explored the Pipedrive data to understand where the funnel actually
lives. The important split is:

```text
deal_changes = opportunity lifecycle
activity     = CRM calls/tasks/meetings
```

The final funnel needs both streams:

- main funnel stages come from deal stage changes
- Sales Call 1 and Sales Call 2 come from activities

The dbt project follows a medallion setup:

```text
public source tables
  -> bronze raw mirrors
  -> silver cleaned CRM event streams
  -> gold business-facing facts and dimensions
  -> rep_sales_funnel_monthly
```

## Source Read

I used the Pipedrive docs to understand the CRM terms before modeling:

- [Pipeline view](https://support.pipedrive.com/en/article/pipeline-view)
- [Activities](https://support.pipedrive.com/en/article/activities)
- [Deals API](https://developers.pipedrive.com/docs/api/v1/Deals)
- [Activities API](https://developers.pipedrive.com/docs/api/v1/Activities)
- [Stages API](https://developers.pipedrive.com/docs/api/v1/Stages)

The main findings:

| Finding | What I did |
|---|---|
| `deal_changes` is an event log, not a clean deals table. | Built deal lifecycle events in silver. |
| `activity` is its own CRM activity stream. | Kept activity reporting separate from deal-stage reporting. |
| Activity deal IDs barely overlap with deal-change deal IDs. | Did not force a fake relationship. |
| Only `meeting` and `sc_2` are funnel activity steps. | Mapped them to Sales Call 1 and Sales Call 2. |
| Raw activity/deal-change rows are duplicated. | Deduplicated in silver. |
| Some deals have multiple `add_time` events. | Used the earliest creation date and flagged the anomaly with a warning test. |
| Deals can re-enter stages. | Used first stage entry for conversion and transitions for movement. |

The activity/deal join issue is the main caveat. The IDs look like they should
join, but in this sample they barely do. I kept both streams, but did not build a
relationship that the data does not support.

## Architecture

The first view shows the full flow from PostgreSQL to the final report:

![Pipedrive medallion lineage](docs/assets/pipedrive_medallion_lineage.png)

The second view focuses on the gold dimensional model and fact grains:

![Pipedrive gold dimensional model](docs/assets/pipedrive_gold_dimensional_model.png)

The model deliberately keeps the deal and activity lifecycles separate.
`activity_deal_id` is useful for grouping activities that share the same source
deal reference, but it is not treated as a reliable foreign key to
`dim_pipedrive__deals`.

## Gold Layer

Gold is the reporting layer. I kept it business-readable and removed
diagnostic/debug fields from the final facts and dimensions.

| Model | Grain | Useful fields exposed |
|---|---|---|
| `dim_pipedrive__deals` | One deal | Creation date, latest stage, max reached stage, latest owner, lost reason. |
| `dim_pipedrive__stages` | One stage | Stage name, funnel step, stage order, sort order. |
| `dim_pipedrive__users` | One user | User name and email. |
| `dim_pipedrive__activity_types` | One activity type | Activity name and Sales Call mapping. |
| `fct_pipedrive__deal_stage_entries` | One deal per first stage reached | Stage entry date/month, days from creation, latest/max flags. |
| `fct_pipedrive__deal_stage_transitions` | One deal stage episode | From/to stage, entered/exited dates, current episode, backward movement, days in stage. |
| `fct_pipedrive__activity_events` | One activity event | Activity type, assignee, done flag, due date/month, sales-funnel flag. |
| `fct_pipedrive__activity_funnel_entries` | One activity deal per Sales Call step | Selected Sales Call activity, funnel sub-step, done flag, due date/month. |
| `rep_sales_funnel_monthly` | One month and funnel step | Required monthly funnel count. |

### How The Funnel Is Counted

- Main deal stages count a deal once, in the month it first reached each stage.
- Sales Call 1 and Sales Call 2 count the earliest due qualifying activity for
  each `activity_deal_id` and Sales Call step.
- Every month and funnel step is scaffolded, so a missing combination appears as
  zero instead of disappearing.

These rules keep conversion counts stable when a deal re-enters a stage or an
activity is rescheduled.

## Running The Project

Start PostgreSQL and load the supplied source data:

```bash
docker compose up
```

Create and activate a virtual environment, then install dbt:

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install dbt-core dbt-postgres
```

Run the mappings and project:

```bash
dbt seed --profiles-dir .
dbt build --profiles-dir .
```

The output schemas are:

```text
public_bronze   raw dbt-controlled copies
public_silver   cleaned CRM event streams
public_gold     business-facing facts, dimensions and report
public_mappings funnel mapping seeds
```

For a quicker gold-only check:

```bash
dbt build --select path:models/gold/pipedrive --profiles-dir .
```

## Quality And Assumptions

Quality controls include:

- source tests for raw assumptions
- silver deduplication
- collapse of consecutive same-stage logs before transition analysis
- relationship tests where the relationship is valid
- accepted values for funnel mappings
- warning test for multiple deal creation events

For this sample, I assumed the source event data is append-only. I therefore
used incremental loading on the two base event streams, with deterministic
event hashes to insert only unseen records.

## Required Funnel Output

The final model is:

```text
public_gold.rep_sales_funnel_monthly
```

Current loaded-data totals, covering January 2024 through February 2025:

| Step | KPI | Total |
|---|---|---:|
| Step 1 | Lead Generation | 1,995 |
| Step 2 | Qualified Lead | 1,479 |
| Step 2.1 | Sales Call 1 | 1,145 |
| Step 3 | Needs Assessment | 1,305 |
| Step 3.1 | Sales Call 2 | 1,123 |
| Step 4 | Proposal/Quote Preparation | 1,086 |
| Step 5 | Negotiation | 894 |
| Step 6 | Closing | 741 |
| Step 7 | Implementation/Onboarding | 588 |
| Step 8 | Follow-up/Customer Success | 479 |
| Step 9 | Renewal/Expansion | 324 |

## Example Queries

Monthly funnel:

```sql
select
    month,
    funnel_step,
    kpi_name,
    deals_count
from public_gold.rep_sales_funnel_monthly
order by month, funnel_step;
```

Time in stage:

```sql
select
    from_stage_name,
    avg(days_in_stage) as avg_days_in_stage,
    count(*) as stage_episodes
from public_gold.fct_pipedrive__deal_stage_transitions
where days_in_stage is not null
group by from_stage_name
order by avg_days_in_stage desc;
```

Activity completion:

```sql
select
    activity_type_name,
    count(*) as activity_events,
    count(*) filter (where is_done) as completed_events
from public_gold.fct_pipedrive__activity_events
group by activity_type_name
order by activity_events desc;
```
