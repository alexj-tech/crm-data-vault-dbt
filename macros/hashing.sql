{#
  Data Vault hash keys.

  hash_key(['col_a', 'col_b'])
    -> MD5 of the business key columns. Values are trimmed and upper-cased
       first, so ' acc-1 ' and 'ACC-1' give the same key.

  hash_diff(['attr_1', 'attr_2'])
    -> MD5 of all descriptive columns. If any attribute changes, the
       hash diff changes, and the satellite stores a new version.

  Nulls are replaced with a fixed marker so NULL and '' do not collide.
#}

{% macro hash_key(columns) -%}
    md5(
        {%- for col in columns %}
        coalesce(upper(trim(cast({{ col }} as varchar))), '^^')
        {%- if not loop.last %} || '||' || {% endif %}
        {%- endfor %}
    )
{%- endmacro %}

{% macro hash_diff(columns) -%}
    md5(
        {%- for col in columns %}
        coalesce(trim(cast({{ col }} as varchar)), '^^')
        {%- if not loop.last %} || '||' || {% endif %}
        {%- endfor %}
    )
{%- endmacro %}
