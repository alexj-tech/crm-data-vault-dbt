-- Quote line: quote <-> product, with line_number as dependent child key
{{ config(unique_key='quote_line_hk') }}
{{ load_link('stg_quote_lines', 'quote_line_hk', ['quote_hk', 'product_hk', 'line_number']) }}
