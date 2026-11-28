-- A quote line connects a quote and a product. line_number is the
-- "dependent child key": it is part of the link key, not a hub.
with source as (
    select * from {{ ref('raw_quote_lines') }}
),

cleaned as (
    select
        upper(trim(quote_id))    as quote_id,
        line_number,
        upper(trim(product_id))  as product_id,
        quantity,
        unit_price,
        discount_pct,
        extracted_at             as load_ts,
        '{{ var("record_source_cpq") }}' as record_source
    from source
)

select
    {{ hash_key(['quote_id', 'line_number', 'product_id']) }} as quote_line_hk,
    {{ hash_key(['quote_id']) }}    as quote_hk,
    {{ hash_key(['product_id']) }}  as product_hk,
    {{ hash_diff(['quantity', 'unit_price', 'discount_pct']) }} as hash_diff,
    *
from cleaned
