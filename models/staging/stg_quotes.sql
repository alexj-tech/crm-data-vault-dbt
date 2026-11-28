with source as (
    select * from {{ ref('raw_quotes') }}
),

cleaned as (
    select
        upper(trim(quote_id))    as quote_id,
        upper(trim(account_id))  as account_id,
        created_date,
        trim(status)             as status,
        upper(trim(currency))    as currency,
        extracted_at             as load_ts,
        '{{ var("record_source_cpq") }}' as record_source
    from source
)

select
    {{ hash_key(['quote_id']) }}                 as quote_hk,
    {{ hash_key(['account_id']) }}               as account_hk,
    {{ hash_key(['quote_id', 'account_id']) }}   as quote_account_hk,   -- link key
    {{ hash_diff(['created_date', 'status', 'currency']) }} as hash_diff,
    *
from cleaned
