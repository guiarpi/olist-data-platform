-- int_seller_performance.sql
-- Aggregates item-level and review-level data up to seller grain.
-- Used as the base for the seller performance mart.
--
-- NOTE: item-grain metrics (revenue, items sold) and order-grain metrics
-- (delivery counts/rates) are aggregated to seller grain *separately*
-- before being joined, each 1-row-per-seller. Joining item-grain and
-- review-grain tables directly on seller_id (without also matching on
-- order_id) causes a cartesian fan-out for any seller with more than one
-- item or more than one review — this previously inflated gross_revenue by
-- several orders of magnitude and pushed late_delivery_pct past 100%.

with items as (
    select * from {{ ref('stg_order_items') }}
),

orders as (
    select * from {{ ref('stg_orders') }}
),

reviews as (
    select * from {{ ref('stg_reviews') }}
),

seller_items as (
    -- item grain: one row per seller + order item
    select
        i.seller_id,
        i.order_id,
        i.item_price,
        i.freight_value,
        i.total_item_value
    from items i
),

seller_item_agg as (
    -- item-grain metrics rolled up to seller grain (no order/review fan-out)
    select
        seller_id,
        count(*)              as total_items_sold,
        sum(total_item_value) as gross_revenue,
        avg(item_price)       as avg_item_price
    from seller_items
    group by 1
),

seller_orders_distinct as (
    -- one row per seller + order (dedupes sellers with multiple items on
    -- the same order, so delivery stats aren't double-counted)
    select distinct
        i.seller_id,
        o.order_id,
        o.ordered_at,
        o.is_delivered,
        o.is_late_delivery
    from items i
    left join orders o on i.order_id = o.order_id
),

seller_order_agg as (
    -- order-grain metrics rolled up to seller grain
    select
        seller_id,
        count(distinct order_id)                            as total_orders,
        sum(case when is_delivered then 1 else 0 end)       as delivered_orders,
        sum(case when is_late_delivery then 1 else 0 end)   as late_deliveries,
        round(
            100.0 * sum(case when is_late_delivery then 1 else 0 end)
            / nullif(sum(case when is_delivered then 1 else 0 end), 0),
            2
        )                                                    as late_delivery_pct,
        min(ordered_at)                                      as first_sale_at,
        max(ordered_at)                                      as last_sale_at
    from seller_orders_distinct
    group by 1
),

seller_reviews_distinct as (
    -- one row per seller + reviewed order (a seller's multiple items on the
    -- same reviewed order should count that review once, not once per item)
    select distinct
        i.seller_id,
        r.order_id,
        r.review_score,
        r.is_negative_review
    from items i
    join reviews r on i.order_id = r.order_id
),

seller_review_agg as (
    select
        seller_id,
        round(avg(review_score), 2)                             as avg_review_score,
        sum(case when is_negative_review then 1 else 0 end)     as negative_review_count
    from seller_reviews_distinct
    group by 1
)

select
    i.seller_id,
    o.total_orders,
    i.total_items_sold,
    i.gross_revenue,
    i.avg_item_price,
    o.delivered_orders,
    o.late_deliveries,
    o.late_delivery_pct,
    r.avg_review_score,
    coalesce(r.negative_review_count, 0) as negative_review_count,
    o.first_sale_at,
    o.last_sale_at
from seller_item_agg i
left join seller_order_agg o on i.seller_id = o.seller_id
left join seller_review_agg r on i.seller_id = r.seller_id
