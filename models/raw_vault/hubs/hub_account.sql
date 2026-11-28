{{ config(unique_key='account_hk') }}
{{ load_hub('stg_accounts', 'account_hk', ['account_id']) }}
