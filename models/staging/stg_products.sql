with source as (
    select * from {{ ref('raw_products') }}
),

cleaned as (
    select
        upper(trim(product_id))  as product_id,
        trim(product_name)       as product_name,
        trim(category)           as category,
        list_price,
        extracted_at             as load_ts,
        '{{ var("record_source_cpq") }}' as record_source
    from source
)

select
    {{ hash_key(['product_id']) }} as product_hk,
    {{ hash_diff(['product_name', 'category', 'list_price']) }} as hash_diff,
    *
from cleaned
