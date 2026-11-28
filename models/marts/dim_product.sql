with latest as (
    select
        *,
        row_number() over (partition by product_hk order by load_ts desc) as rn
    from {{ ref('sat_product_details') }}
)

select
    h.product_hk,
    h.product_id,
    s.product_name,
    s.category,
    s.list_price as current_list_price
from {{ ref('hub_product') }} h
join latest s
    on h.product_hk = s.product_hk
   and s.rn = 1
