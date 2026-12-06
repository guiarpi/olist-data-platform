**Part 1 of 6 in the [Olist data portfolio](https://guiarpi.github.io/olist-portfolio/)** · **Platform** → [Governance](https://github.com/guiarpi/olist-data-governance) → [Business case](https://github.com/guiarpi/olist-business-case) → [Product analytics](https://github.com/guiarpi/olist-product-analytics) → Power BI (in progress) → [Overview](https://guiarpi.github.io/olist-portfolio/)

# olist-data-platform

An ELT pipeline on the Olist Brazilian e-commerce dataset (~100k orders, 2016–2018).
Raw CSVs land untouched in DuckDB, then dbt transforms them through staging →
intermediate → marts into three tables ready for analysis: orders, seller
performance (revenue tiers and risk status) and RFM customer segments.

This repo is the **single source of truth** for the Olist portfolio: every number
in the sibling projects traces back to these marts (see [Olist portfolio](#olist-portfolio)).

## Key numbers

Reproduced by `notebooks/olist_analysis.ipynb` on the full dataset:

| Metric | Value |
|---|---|
| Orders / GMV | 99,441 orders, R$ 15,843,553.24 |
| Late delivery rate (of delivered orders) | 6.77% |
| Avg review: on time vs late | 4.29 vs 2.27 (62% of late orders get a negative review) |
| Revenue share of top 5% / top 20% of sellers | 52.39% / 82.06% |
| Seller risk status | 111 at-risk (3.59% of sellers, 3.11% of revenue); 1,329 with too little history to judge |
| Customers who ordered exactly once | 97.00% of 93,358 |

![Monthly GMV](docs/img/monthly_gmv.png)
![Customer segments](docs/img/customer_segments.png)

## Architecture

```mermaid
flowchart LR
    A[Kaggle: Olist CSVs<br/>or committed data/sample] -->|ingestion/load_olist.py| C[(DuckDB: raw schema)]
    C -->|staging| D[7 staging views]
    D -->|intermediate, ephemeral| E[int_order_reviews<br/>int_orders_enriched<br/>int_seller_performance]
    E -->|marts| F[(mart_orders<br/>mart_seller_performance<br/>mart_customer_segments)]
    F --> G[dbt docs: lineage + column descriptions]
    F --> H[BI / notebooks / sibling repos]
```

**Why ELT:** raw data lands untouched, and every transformation is version-controlled
SQL in dbt. Raw history stays auditable, and every step is testable on its own.

| Layer | Tool |
|---|---|
| Ingestion | Python + DuckDB (`read_csv_auto`) |
| Warehouse | DuckDB |
| Transformation and tests | dbt Core 1.12 (`dbt-duckdb`) |
| CI | GitHub Actions: `dbt build` on a committed 300-order sample, no secrets needed |
| Local commands | `Makefile` |

## Metric definitions

| Term | Definition |
|---|---|
| **GMV** | `sum(order_gross_value)` = item price + freight, all order statuses. Seller `gross_revenue` uses the same basis and reconciles to GMV to the cent (tested). `item_revenue` / `freight_revenue` give the split. |
| **Late delivery** | Delivered order whose delivery **date** is after the estimated delivery **date**. Same-day delivery is on time. Rate = late / delivered orders. |
| **Review score** | One review per order: the most recent, with a deterministic tie-break. |
| **Seller risk status** | `insufficient_history` if fewer than 5 delivered orders; otherwise `at_risk` if avg review < 3.0 or late rate > 20%; else `healthy`. Thresholds are dbt `vars` in `dbt_project.yml`. |
| **Customer** | `customer_unique_id` (the person). Olist's `customer_id` is issued per order. |
| **Customer segments** | Repeat buyers (2+ delivered orders): `champions` / `loyal` / `at_risk` by recency quintile. One-time buyers: `recent_one_time` / `cooling_one_time` / `lapsed_high_value` / `lost` by recency, then spend. |

## Data quality: issues found and fixed

Each issue below was caught by checking marts against independent totals, then fixed
at the source, with a test added so it can't come back:

1. **Seller revenue inflated ~2000x.** A cartesian join between item-grain and
   review-grain tables. Fixed by aggregating each grain separately. Test:
   `assert_seller_revenue_reconciles_with_orders`.
2. **RFM scores inverted.** NTILE sort direction made "champions" the lowest spenders.
   Test: `assert_rfm_scores_monotonic`.
3. **RFM segments were random.** 97% of customers have one order, so a frequency
   quintile split tens of thousands of ties arbitrarily. 96% of "loyal" customers had
   one order, and segment sizes changed on every rebuild (at_risk 24,952 → 19,024 with
   no code change). Fixed with fixed frequency bins and a repeat-first segment design.
   Tests: `assert_segments_respect_repeat_status`, a strict `assert_rfm_scores_monotonic`.
4. **Same-day deliveries counted as late.** A timestamp was compared with a midnight
   date estimate. 1,292 on-time orders were flagged late, inflating the late rate from
   6.77% to 8.11%. Test: `assert_late_only_when_delivered`.
5. **At-risk sellers judged on 1–3 orders.** 391 of 545 "at-risk" sellers had fewer
   than 5 deliveries, and NULL rates were silently treated as healthy. A minimum-history
   rule and an explicit `risk_status` replace this. Test: `assert_at_risk_requires_min_history`.
6. **Non-deterministic review choice.** Review dates have no time, so "most recent"
   ties were broken arbitrarily. A shared `int_order_reviews` model now picks
   deterministically for both the order and seller paths.

## Testing

`dbt build` runs 13 models and 66 tests:
- source tests (`_sources.yml`)
- mart column tests (`_marts.yml`): keys, not-null, accepted values for scores, segments and statuses, a custom `non_negative` generic test
- 7 singular business-rule tests (`dbt/tests/`)

`assert_payments_match_order_total` is set to *warn*: about 250 orders (0.25%) differ
between payments and item + freight because of vouchers and interest. That's a
property of the source data, not a pipeline bug.

## Run it

```bash
make install && source .venv/bin/activate
make ingest-sample      # or download the full dataset into data/raw/ and `make ingest`
make build              # dbt build
make dbt-docs           # lineage graph at localhost:8080
```

Details in [`SETUP.md`](SETUP.md). Data model diagrams in [`docs/erd.md`](docs/erd.md).

## Roadmap

- Publish dbt docs (lineage graph) to GitHub Pages from CI
- `dim_products` with English category names (source already loaded, not yet modelled)
- Snapshot of order status (SCD2) and incremental models
- dbt model contracts and source freshness checks
- Semantic layer / metric definitions in MetricFlow

## Olist portfolio

| Part | Repo | What it is |
|---|---|---|
| 1 | **olist-data-platform** (this repo) | ELT pipeline and dbt project (DuckDB) that builds the marts |
| 2 | [olist-data-governance](https://github.com/guiarpi/olist-data-governance) | Data contracts enforced in CI, generated dictionary, quality scorecard, LGPD privacy notes |
| 3 | [olist-business-case](https://github.com/guiarpi/olist-business-case) | Seller growth case study: SQL, deck, executive summary, [live dashboard](https://guiarpi.github.io/olist-business-case/deck/dashboard.html) |
| 4 | [olist-product-analytics](https://github.com/guiarpi/olist-product-analytics) | Segmentation, engagement, A/B test design, regional delivery |
| 5 | Power BI dashboard | Power BI dashboard on the same marts (in progress) |
| 6 | [olist-portfolio](https://github.com/guiarpi/olist-portfolio) | [Landing page](https://guiarpi.github.io/olist-portfolio/): how the projects connect and what they found |

## License

Code: MIT (see [LICENSE](LICENSE)). The Olist dataset and data derived from it are under the dataset's license,
[CC BY-NC-SA 4.0](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce).

---

*Dataset: [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce), CC BY-NC-SA 4.0.*
