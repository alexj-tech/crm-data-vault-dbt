-- Every account must have exactly one current row in the SCD2 dimension
select account_id, count(*) as current_rows
from {{ ref('dim_account_history') }}
where is_current
group by account_id
having count(*) <> 1
