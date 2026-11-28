-- Won revenue and win rate by month, region and product category
with lines as (
    select
        cast(date_trunc('month', f.quote_date) as date) as month,
        a.region,
        p.category,
        f.quote_id,
        f.quote_status,
        f.net_amount
    from {{ ref('fct_quote_lines') }} f
    join {{ ref('dim_account') }} a on a.account_hk = f.account_hk
    join {{ ref('dim_product') }} p on p.product_hk = f.product_hk
)

select
    month,
    region,
    category,
    count(distinct quote_id)                                        as quotes,
    count(distinct case when quote_status = 'Won' then quote_id end) as won_quotes,
    count(distinct case when quote_status = 'Lost' then quote_id end) as lost_quotes,
    round(sum(case when quote_status = 'Won' then net_amount else 0 end), 2) as won_revenue,
    round(
        count(distinct case when quote_status = 'Won' then quote_id end) * 1.0
        / nullif(count(distinct case when quote_status in ('Won', 'Lost') then quote_id end), 0),
        3
    ) as win_rate
from lines
group by month, region, category
