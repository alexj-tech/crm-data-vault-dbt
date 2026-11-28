-- A discount can never make the net amount bigger than the gross amount
select *
from {{ ref('fct_quote_lines') }}
where net_amount > gross_amount
