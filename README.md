# CRM Data Vault 2.0 with dbt

![dbt CI](https://github.com/alexj-tech/crm-data-vault-dbt/actions/workflows/ci.yml/badge.svg)

A Data Vault 2.0 warehouse for sales quote data, built with **dbt** and **SQL**.
It models a CRM + CPQ (Configure-Price-Quote) source, similar to the SAP C4C and
SAP CPQ systems I integrated into Snowflake at Signify, and turns it into
reporting tables for revenue and win rate.

Runs locally on DuckDB with one command. A Snowflake target is included in
`profiles.yml`; the SQL uses only standard functions so it works on both.

## Data model

```mermaid
flowchart LR
    subgraph Source["Raw extracts (2 daily loads)"]
        RA[raw_accounts]
        RP[raw_products]
        RQ[raw_quotes]
        RL[raw_quote_lines]
    end

    subgraph Staging["Staging (views)"]
        SA[stg_accounts]
        SP[stg_products]
        SQ[stg_quotes]
        SL[stg_quote_lines]
    end

    subgraph Vault["Raw Vault (incremental, insert-only)"]
        HA((hub_account))
        HP((hub_product))
        HQ((hub_quote))
        LQA{{link_quote_account}}
        LQL{{link_quote_line}}
        SAD[sat_account_details]
        SPD[sat_product_details]
        SQD[sat_quote_details]
        SLD[sat_quote_line_details]
    end

    subgraph Marts["Marts (tables)"]
        DA[dim_account]
        DAH[dim_account_history<br/>SCD Type 2]
        DP[dim_product]
        F[fct_quote_lines]
        M[mart_monthly_won_revenue]
    end

    RA --> SA --> HA & SAD
    RP --> SP --> HP & SPD
    RQ --> SQ --> HQ & LQA & SQD
    RL --> SL --> LQL & SLD
    HA & SAD --> DA & DAH
    HP & SPD --> DP
    HQ & LQA & LQL & SQD & SLD --> F
    F & DA & DP --> M
```

| Layer      | What it does |
|------------|--------------|
| **Staging**   | Trims and upper-cases keys, fixes messy values, adds MD5 hash keys and hash diffs, tags every row with its record source (`SAP_C4C` / `SAP_CPQ`) |
| **Hubs**      | One row per business key (account, product, quote) |
| **Links**     | Relationships: quote → account, quote → product per line (`line_number` as dependent child key) |
| **Satellites**| Descriptive attributes with full history. A new version is stored only when the hash diff changes, so re-sent unchanged records are skipped |
| **Marts**     | Current dimensions, an SCD Type 2 account history, a quote-line fact table and a monthly revenue / win-rate mart |

## What this project shows

- **Data Vault 2.0 modelling**: hubs, links, satellites, hash keys, hash diffs, record source, load timestamps
- **Reusable dbt macros**: `load_hub`, `load_link` and `load_satellite` hold the loading rules once; every vault model is a 1–2 line macro call
- **Incremental models**: insert-only loads that only add new keys and changed versions. Tested: loading extract 1 then extract 2 incrementally gives exactly the same result as a full refresh
- **History tracking**: account segment changes and product price changes are kept as versions; `dim_account_history` turns them into `valid_from` / `valid_to` rows
- **41 data tests**: unique, not null, accepted values, relationships between links and hubs, a custom generic test, and singular tests (one current row per account, net ≤ gross, no duplicate satellite versions)
- **CI with GitHub Actions**: full build + tests, then an incremental re-run to prove there are no duplicates

## The data

`scripts/generate_data.py` creates a fake but realistic dataset with two extracts:

| Extract     | Contents |
|-------------|----------|
| 2026-10-01  | 50 accounts, 24 products, 220 quotes, ~670 quote lines |
| 2026-11-01  | 10 new accounts, 10 accounts that changed segment, 5 unchanged re-sends, 6 new products, 6 price changes, 100 new quotes, status updates on open quotes |

Some values are messy on purpose (extra spaces in names, lower-case country codes) so the staging layer has real cleaning to do.

## How to run

```bash
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt

python scripts/generate_data.py    # creates the seed CSVs (same data every time)
dbt build --profiles-dir .        # loads seeds, builds all models, runs all tests
dbt docs generate --profiles-dir . && dbt docs serve --profiles-dir .   # lineage graph
```

Look at the results:

```python
import duckdb
con = duckdb.connect("crm_vault.duckdb")
con.sql("SELECT * FROM marts.mart_monthly_won_revenue ORDER BY month DESC, won_revenue DESC").show()
con.sql("SELECT * FROM marts.dim_account_history WHERE account_id = 'ACC-0008'").show()
```

To run on Snowflake instead, set `SNOWFLAKE_ACCOUNT`, `SNOWFLAKE_USER` and
`SNOWFLAKE_PASSWORD`, install `dbt-snowflake`, and add `--target snowflake`.

## Project structure

```
├── macros/
│   ├── hashing.sql            # hash_key() and hash_diff()
│   ├── data_vault.sql         # load_hub(), load_link(), load_satellite()
│   └── test_unique_combination.sql
├── models/
│   ├── staging/               # 4 views
│   ├── raw_vault/             # 3 hubs, 2 links, 4 satellites (incremental)
│   └── marts/                 # dimensions, fact, revenue mart
├── seeds/                     # CSV extracts, created by scripts/generate_data.py
├── tests/                     # singular data tests
├── scripts/generate_data.py
└── .github/workflows/ci.yml
```

## Tech stack

dbt · SQL · Jinja · Data Vault 2.0 · DuckDB · Snowflake-ready · Python · GitHub Actions
