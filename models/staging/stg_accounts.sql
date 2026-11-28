-- Clean the raw account extract and add Data Vault keys.
with source as (
    select * from {{ ref('raw_accounts') }}
),

cleaned as (
    select
        upper(trim(account_id))     as account_id,
        trim(account_name)          as account_name,
        upper(trim(region))         as region,
        upper(trim(country_code))   as country_code,
        trim(segment)               as segment,
        extracted_at                as load_ts,
        '{{ var("record_source_crm") }}' as record_source
    from source
)

select
    {{ hash_key(['account_id']) }} as account_hk,
    {{ hash_diff(['account_name', 'region', 'country_code', 'segment']) }} as hash_diff,
    *
from cleaned
