-- PUXTI [high confidence]
-- Entity redefined: model.clariva.stg_opportunities
-- Reasoning: The entity redefinition states that after the Salesforce migration, an opportunity's deal value must be computed as the sum of stg_order_lines.total_price grouped by opportunity_id, and that stg_oppo…
-- ⚠️  Apply upstream changes first — this model depends on them.
-- Please verify this change is correct before merging.
-- This model aggregates open pipeline by stage and account tier.
-- Deal value is now derived from stg_order_lines.total_price (summed per opportunity),
-- as stg_opportunities.total_value is no longer reliable post-Salesforce migration.

with open_opportunities as (
    select
        o.opportunity_id,
        o.account_id,
        o.stage,
        o.close_date,
        o.created_at
    from {{ ref('stg_opportunities') }} o
    where o.is_closed = false
),

accounts as (
    select
        account_id,
        tier
    from {{ ref('stg_accounts') }}
),

order_line_values as (
    select
        opportunity_id,
        sum(total_price) as deal_value
    from {{ ref('stg_order_lines') }}
    group by opportunity_id
),

joined as (
    select
        o.opportunity_id,
        o.stage,
        o.close_date,
        a.tier,
        coalesce(ol.deal_value, 0) as deal_value
    from open_opportunities o
    left join accounts a on o.account_id = a.account_id
    left join order_line_values ol on o.opportunity_id = ol.opportunity_id
)

select
    stage,
    tier,
    count(opportunity_id)   as opportunity_count,
    sum(deal_value)         as pipeline_value,
    avg(deal_value)         as avg_deal_size
from joined
group by stage, tier
order by stage, tier
