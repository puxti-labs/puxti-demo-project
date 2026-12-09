-- PUXTI [high confidence]
-- Entity redefined: model.clariva.stg_opportunities
-- Reasoning: The redefinition changes how deal value is calculated (sum of order lines vs
-- ⚠️  Apply upstream changes first — this model depends on them.
-- Please verify this change is correct before merging.
-- Win rate by stage entry. This model counts opportunities — not amounts —
-- so it is unaffected by the deprecation of total_value in stg_opportunities.
-- After the Salesforce migration, deal value is derived from stg_order_lines;
-- this model intentionally ignores value fields.
--
-- IMPORTANT: The migration may introduce duplicate opportunity_id rows in
-- stg_opportunities. A deduplication step (ROW_NUMBER by opportunity_id,
-- ordered by close_date desc) is applied defensively to prevent inflated
-- opportunity_count and won_count.

with deduped_opportunities as (
    select *
    from (
        select
            opportunity_id,
            account_id,
            stage,
            is_won,
            is_closed,
            close_date,
            row_number() over (
                partition by opportunity_id
                order by close_date desc
            ) as rn
        from {{ ref('stg_opportunities') }}
    ) ranked
    where rn = 1
),

closed_opportunities as (
    select
        opportunity_id,
        account_id,
        stage,
        is_won,
        close_date,
        date_part('year', close_date)       as close_year,
        date_trunc('quarter', close_date)   as close_quarter
    from deduped_opportunities
    where is_closed = true
),

accounts as (
    select account_id, tier
    from {{ ref('stg_accounts') }}
),

joined as (
    select
        o.stage,
        o.is_won,
        o.close_year,
        o.close_quarter,
        a.tier
    from closed_opportunities o
    left join accounts a on o.account_id = a.account_id
)

select
    close_year,
    close_quarter,
    tier,
    count(*)                                                    as opportunity_count,
    sum(case when is_won then 1 else 0 end)                    as won_count,
    round(
        sum(case when is_won then 1 else 0 end)::decimal
        / nullif(count(*), 0) * 100,
        1
    )                                                           as win_rate_pct
from joined
group by close_year, close_quarter, tier
order by close_year, close_quarter, tier
