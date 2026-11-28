{{ config(unique_key='quote_hk') }}
{{ load_hub('stg_quotes', 'quote_hk', ['quote_id']) }}
