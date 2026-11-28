-- Satellites must not store two versions in a row with the same hash diff.
-- If this fails, the change detection in load_satellite is broken.
select account_hk, load_ts
from (
    select
        account_hk,
        load_ts,
        hash_diff,
        lag(hash_diff) over (partition by account_hk order by load_ts) as prev_hash_diff
    from {{ ref('sat_account_details') }}
) as t
where hash_diff = prev_hash_diff
