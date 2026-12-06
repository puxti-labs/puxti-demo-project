-- Revenue per closed-won opportunity, summed from its order lines.
--
-- Since the Salesforce migration an opportunity has one or more order lines,
-- and the opportunity amount no longer holds the deal value. deal_value is the
-- sum of stg_order_lines.total_price for the opportunity.

with won_opportunities as (
    select
        o.opportunity_id,
        o.account_id,
        o.opportunity_name,
        o.close_date
    from {{ ref('stg_opportunities') }} o
    where o.is_won = true
),

order_line_totals as (
    select
        opportunity_id,
        sum(total_price) as deal_value
    from {{ ref('stg_order_lines') }}
    group by opportunity_id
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
        coalesce(l.deal_value, 0)           as deal_value,
        a.account_id,
        a.account_name,
        a.industry,
        a.tier,
        date_trunc('month', o.close_date)   as close_month,
        date_trunc('quarter', o.close_date) as close_quarter,
        date_part('year', o.close_date)     as close_year
    from won_opportunities o
    left join order_line_totals l on o.opportunity_id = l.opportunity_id
    left join accounts a on o.account_id = a.account_id
)

select
    *,
    sum(deal_value) over (
        partition by close_month
    )                                       as monthly_revenue,
    sum(deal_value) over (
        partition by close_quarter
    )                                       as quarterly_revenue
from joined
