-- Which account a quote belongs to
{{ config(unique_key='quote_account_hk') }}
{{ load_link('stg_quotes', 'quote_account_hk', ['quote_hk', 'account_hk']) }}
