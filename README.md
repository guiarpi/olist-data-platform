# olist-data-platform

A production-style ELT pipeline on the Brazilian e-commerce dataset from
Olist: raw CSVs land untouched in DuckDB, then dbt transforms them through a
staging → intermediate → marts model into three analysis-ready tables —
including RFM customer segmentation and seller risk scoring, not just plain
rollups.

## Architecture

```mermaid
flowchart LR
    A[Kaggle: Olist dataset] -->|ingestion/load_olist.py| B[data/raw/*.csv]
    B -->|load_olist.py| C[(DuckDB: raw schema)]
    C -->|dbt run: staging| D[7 staging views]
    D -->|dbt run: intermediate| E[ephemeral rollups\nint_orders_enriched\nint_seller_performance]
    E -->|dbt run: marts| F[(mart_orders\nmart_seller_performance\nmart_customer_segments)]
    F --> G[dbt docs\nlineage + descriptions]
    F --> H[BI / analysis / Jupyter]

    subgraph CI["GitHub Actions (on push, using a committed sample CSV)"]
        B
        C
        D
        E
        F
    end
```

**Why ELT, not ETL:** raw data lands untouched in DuckDB first; every
transformation is version-controlled SQL in dbt, not baked into the
ingestion script. Raw history stays auditable, and every step is testable
and documented independently.

## Stack

| Layer | Tool |
|---|---|
| Ingestion | Python (`kaggle`, `duckdb`) |
| Warehouse | DuckDB (local, free) |
| Transformation | dbt Core (`dbt-duckdb` adapter) |
| Orchestration | GitHub Actions (on push, sample-data based — no Kaggle secrets needed) |
| Docs / lineage | dbt docs (auto-generated) |
| Local commands | `Makefile` (`make install`, `make ingest`, `make dbt-run`, `make dbt-test`, `make dbt-docs`) |

## Repo structure

```
olist-data-platform/
├── ingestion/
│   └── load_olist.py          # CSVs -> DuckDB raw schema
├── dbt/
│   ├── models/
│   │   ├── staging/           # 1:1 renamed/typed views over raw sources
│   │   ├── intermediate/      # ephemeral rollups (no extra tables)
│   │   └── marts/             # mart_orders, mart_seller_performance, mart_customer_segments
│   ├── tests/                 # singular (custom) tests
│   ├── dbt_project.yml
│   └── profiles.yml
├── docs/
│   └── erd.md                 # entity relationship diagrams (Mermaid)
├── .github/workflows/
│   └── dbt_run.yml            # CI: load sample data -> dbt run -> dbt test -> dbt docs
├── Makefile
└── requirements.txt
```

## Data model

1. **Staging** (`stg_*`) — one view per raw source table. Renames columns,
   casts types, adds a couple of cheap derived flags (`is_delivered`,
   `is_late_delivery`, `is_negative_review`). No aggregation.
2. **Intermediate** (`int_*`, ephemeral) — `int_orders_enriched` joins
   orders + items + payments + reviews + customers to order grain;
   `int_seller_performance` rolls items + reviews up to seller grain.
   Ephemeral means these compile inline — no extra database objects.
3. **Marts** (materialized as tables):
   - `mart_orders` — order-grain fact table for revenue, delivery, and
     satisfaction analysis.
   - `mart_seller_performance` — seller-level revenue tier (platinum →
     bronze) and an `is_at_risk` flag (low review score or high late
     delivery rate).
   - `mart_customer_segments` — RFM (recency, frequency, monetary)
     segmentation of customers into `champions`, `loyal`, `at_risk`,
     `lost`, etc.

Full ERD: [`docs/erd.md`](docs/erd.md).

## Testing

Source tables have schema tests (`unique`, `not_null`, `accepted_values`)
defined in `dbt/models/staging/_sources.yml`. Marts have their own tests in
`dbt/models/marts/_marts.yml` — `unique`/`not_null` on each mart's grain key,
plus `accepted_values` on `order_status`, `revenue_tier`, and
`customer_segment`.

A singular test (`dbt/tests/assert_payments_match_order_total.sql`) checks
that each order's total payments reconcile with its item + freight total
within a small tolerance — a business-logic check generic schema tests
can't express.

Run everything with:

```bash
cd dbt && dbt build
```

## Setup

See [`SETUP.md`](SETUP.md) for the full step-by-step (Kaggle auth, venv,
ingestion, dbt run, docs). Short version:

```bash
make install                        # venv + deps
kaggle datasets download -d olistbr/brazilian-ecommerce --unzip -p data/raw/
make ingest                         # CSVs -> DuckDB
cd dbt && dbt build                 # run + test everything
dbt docs generate && dbt docs serve # lineage + docs at localhost:8080
```

## CI/CD

`.github/workflows/dbt_run.yml` runs on every push touching `dbt/**`: loads
a small sample CSV committed to the repo (so CI doesn't need Kaggle
credentials), then runs `dbt run`, `dbt test`, and `dbt docs generate`.

## What this demonstrates

- Modern data stack fundamentals: ELT (not ETL), modular SQL, layered
  transformations.
- Business-oriented data modeling: RFM segmentation and seller risk scoring,
  not just table rollups.
- Data testing and documentation as first-class citizens.
- CI that's actually runnable without secrets, via committed sample data.

---

*Dataset: [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (~100k orders, 2016–2018).*
