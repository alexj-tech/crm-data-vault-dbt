-- Current version of each account (one row per account)
with latest as (
    select
        *,
        row_number() over (partition by account_hk order by load_ts desc) as rn
    from {{ ref('sat_account_details') }}
)

select
    h.account_hk,
    h.account_id,
    s.account_name,
    s.region,
    s.country_code,
    s.segment,
    h.load_ts  as first_seen_at,
    s.load_ts  as last_changed_at
from {{ ref('hub_account') }} h
join latest s
    on h.account_hk = s.account_hk
   and s.rn = 1
