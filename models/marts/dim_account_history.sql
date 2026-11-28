-- Type 2 slowly changing dimension built from the satellite:
-- every version of an account with its valid_from / valid_to window.
select
    h.account_id,
    s.account_name,
    s.region,
    s.country_code,
    s.segment,
    s.load_ts as valid_from,
    lead(s.load_ts) over (partition by s.account_hk order by s.load_ts) as valid_to,
    lead(s.load_ts) over (partition by s.account_hk order by s.load_ts) is null as is_current
from {{ ref('sat_account_details') }} s
join {{ ref('hub_account') }} h
    on h.account_hk = s.account_hk
