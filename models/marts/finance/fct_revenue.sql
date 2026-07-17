-- PUXTI [high confidence]
-- Entity redefined: model.clariva.stg_opportunities
-- Reasoning: The new definition states that an opportunity's deal value must now come from summing stg_order_lines.total_price grouped by opportunity_id, and that total_value from stg_opportunities must no longer…
-- ⚠️  Apply upstream changes first — this model depends on them.
-- Please verify this change is correct before merging.
-- fct_revenue
-- Updated to derive deal value from stg_order_lines.total_price
-- per the post-Salesforce-migration definition of opportunity revenue.
-- total_value from stg_opportunities is intentionally NOT used.

with order_line_values as (
    select
        opportunity_id,
        sum(total_price) as deal_value
    from {{ ref('stg_order_lines') }}
    group by opportunity_id
),

won_opportunities as (
    select
        o.opportunity_id,
        o.account_id,
        o.opportunity_name,
        o.close_date
    from {{ ref('stg_opportunities') }} o
    where o.is_won = true
),

accounts as (
    select
        account_id,
        account_name,
        industry,
        tier
    from {{ ref('stg_accounts') }}
),

joined as (
    select
        o.opportunity_id,
        o.opportunity_name,
        o.close_date,
        coalesce(ol.deal_value, 0)              as deal_value,
        a.account_id,
        a.account_name,
        a.industry,
        a.tier,
        date_trunc('month', o.close_date)       as close_month,
        date_trunc('quarter', o.close_date)     as close_quarter,
        date_part('year', o.close_date)         as close_year
    from won_opportunities o
    left join order_line_values ol on o.opportunity_id = ol.opportunity_id
    left join accounts a on o.account_id = a.account_id
)

select
    *,
    sum(deal_value) over (
        partition by close_month
    )                                           as monthly_revenue,
    sum(deal_value) over (
        partition by close_quarter
    )                                           as quarterly_revenue
from joined
