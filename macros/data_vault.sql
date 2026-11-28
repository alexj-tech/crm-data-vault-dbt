{#
  Reusable Data Vault 2.0 loading patterns.
  Every hub, link and satellite model is one call to one of these macros,
  so the loading rules live in one place.
#}


{# ---------------------------------------------------------------
   HUB: one row per unique business key, insert-only.
   --------------------------------------------------------------- #}
{% macro load_hub(source_model, hash_key, business_keys) %}
with source as (
    select
        {{ hash_key }},
        {{ business_keys | join(', ') }},
        load_ts,
        record_source,
        row_number() over (partition by {{ hash_key }} order by load_ts) as rn
    from {{ ref(source_model) }}
)

select
    {{ hash_key }},
    {{ business_keys | join(', ') }},
    load_ts,
    record_source
from source
where rn = 1   -- first time we saw this key
{% if is_incremental() %}
  and {{ hash_key }} not in (select {{ hash_key }} from {{ this }})
{% endif %}
{% endmacro %}


{# ---------------------------------------------------------------
   LINK: one row per unique relationship between hubs, insert-only.
   --------------------------------------------------------------- #}
{% macro load_link(source_model, link_hash_key, foreign_hash_keys) %}
with source as (
    select
        {{ link_hash_key }},
        {{ foreign_hash_keys | join(', ') }},
        load_ts,
        record_source,
        row_number() over (partition by {{ link_hash_key }} order by load_ts) as rn
    from {{ ref(source_model) }}
)

select
    {{ link_hash_key }},
    {{ foreign_hash_keys | join(', ') }},
    load_ts,
    record_source
from source
where rn = 1
{% if is_incremental() %}
  and {{ link_hash_key }} not in (select {{ link_hash_key }} from {{ this }})
{% endif %}
{% endmacro %}


{# ---------------------------------------------------------------
   SATELLITE: descriptive attributes with full history, insert-only.
   A new row is stored only when the hash diff is different from the
   previous version of the same key. Re-sent unchanged records are skipped.
   --------------------------------------------------------------- #}
{% macro load_satellite(source_model, hash_key, payload) %}
with source as (
    select
        {{ hash_key }},
        hash_diff,
        {{ payload | join(', ') }},
        load_ts,
        record_source
    from {{ ref(source_model) }}
    {% if is_incremental() %}
    where load_ts > (select max(load_ts) from {{ this }})
    {% endif %}
),

{% if is_incremental() %}
-- latest version already stored for each key
current_rows as (
    select {{ hash_key }}, hash_diff
    from (
        select
            {{ hash_key }},
            hash_diff,
            row_number() over (partition by {{ hash_key }} order by load_ts desc) as rn
        from {{ this }}
    ) as t
    where rn = 1
),
{% endif %}

ordered as (
    select
        source.*,
        lag(hash_diff) over (partition by {{ hash_key }} order by load_ts) as prev_hash_diff
    from source
)

select
    ordered.{{ hash_key }},
    ordered.hash_diff,
    {% for col in payload %}ordered.{{ col }},{% endfor %}
    ordered.load_ts,
    ordered.record_source
from ordered
{% if is_incremental() %}
left join current_rows
    on ordered.{{ hash_key }} = current_rows.{{ hash_key }}
where ordered.hash_diff is distinct from coalesce(ordered.prev_hash_diff, current_rows.hash_diff)
{% else %}
where ordered.hash_diff is distinct from ordered.prev_hash_diff
{% endif %}
{% endmacro %}
