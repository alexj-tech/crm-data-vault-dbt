-- Fact table at quote-line grain, with the current quote status.
with quote_status as (
    select quote_hk, created_date, status, currency
    from (
        select *, row_number() over (partition by quote_hk order by load_ts desc) as rn
        from {{ ref('sat_quote_details') }}
    ) as t
    where rn = 1
),

line_values as (
    select quote_line_hk, quantity, unit_price, discount_pct
    from (
        select *, row_number() over (partition by quote_line_hk order by load_ts desc) as rn
        from {{ ref('sat_quote_line_details') }}
    ) as t
    where rn = 1
)

select
    hq.quote_id,
    ll.line_number,
    qa.account_hk,
    ll.product_hk,
    qs.created_date                          as quote_date,
    qs.status                                as quote_status,
    qs.currency,
    lv.quantity,
    lv.unit_price,
    lv.discount_pct,
    round(lv.quantity * lv.unit_price, 2)                        as gross_amount,
    round(lv.quantity * lv.unit_price * (1 - lv.discount_pct), 2) as net_amount
from {{ ref('link_quote_line') }} ll
join {{ ref('hub_quote') }}          hq on hq.quote_hk = ll.quote_hk
join {{ ref('link_quote_account') }} qa on qa.quote_hk = ll.quote_hk
join quote_status                    qs on qs.quote_hk = ll.quote_hk
join line_values                     lv on lv.quote_line_hk = ll.quote_line_hk
