# Entity Relationship Diagram — olist-data-platform

## Marts layer (what analysts query)

```mermaid
erDiagram
    mart_orders {
        string order_id PK
        string customer_id
        string customer_unique_id
        string order_status
        boolean is_delivered
        boolean is_late_delivery
        timestamp ordered_at
        timestamp delivered_at
        int days_to_deliver
        int item_count
        decimal order_gross_value
        decimal payment_total
        int review_score
    }

    mart_seller_performance {
        string seller_id PK
        int total_orders
        decimal gross_revenue
        decimal late_delivery_pct
        decimal avg_review_score
        string revenue_tier
        boolean is_at_risk
    }

    mart_customer_segments {
        string customer_unique_id PK
        int recency_days
        int frequency
        decimal monetary_value
        int rfm_total
        string customer_segment
    }
```

`mart_orders` and `mart_customer_segments` share `customer_unique_id`;
`mart_orders` line items roll up into `mart_seller_performance` via `seller_id`
(the join happens upstream, in `int_seller_performance`).

## Raw source tables (pre-transformation)

```mermaid
erDiagram
    orders ||--o{ order_items : contains
    orders ||--o{ order_payments : "paid via"
    orders ||--o{ order_reviews : receives
    orders }o--|| customers : "placed by"
    order_items }o--|| products : references
    order_items }o--|| sellers : "fulfilled by"
    products }o--|| category_translation : categorized_by
```

## Transformation flow

```mermaid
flowchart LR
    raw[(raw schema\n8 source tables)] --> stg[staging\n7 views]
    stg --> int_orders[int_orders_enriched\nephemeral]
    stg --> int_sellers[int_seller_performance\nephemeral]
    int_orders --> mart_orders[mart_orders]
    int_orders --> mart_customers[mart_customer_segments\nRFM segmentation]
    int_sellers --> mart_sellers[mart_seller_performance\nrevenue tiers + risk flag]
```
