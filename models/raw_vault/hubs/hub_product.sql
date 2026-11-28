{{ config(unique_key='product_hk') }}
{{ load_hub('stg_products', 'product_hk', ['product_id']) }}
