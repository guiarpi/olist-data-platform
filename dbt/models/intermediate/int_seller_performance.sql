-- int_seller_performance.sql
-- Aggregates item-level and review-level data up to seller grain.
-- Used as the base for the seller performance mart.

with items as (
    select * from {{ ref('stg_order_items') }}
),

orders as (
    select * from {{ ref('stg_orders') }}
),

reviews as (
    select * from {{ ref('stg_reviews') }}
),

seller_orders as (
    select
        i.seller_id,
        o.order_id,
        o.ordered_at,
        o.is_delivered,
        o.is_late_delivery,
        i.item_price,
        i.freight_value,
        i.total_item_value
    from items i
    left join orders o on i.order_id = o.order_id
),

seller_reviews as (
    select
        i.seller_id,
        r.review_score,
        r.is_negative_review
    from items i
    left join reviews r on i.order_id = r.order_id
    where r.review_score is not null
)

select
    so.seller_id,

    count(distinct so.order_id)                         as total_orders,
    count(*)                                            as total_items_sold,
    sum(so.total_item_value)                            as gross_revenue,
    avg(so.item_price)                                  as avg_item_price,

    sum(case when so.is_delivered then 1 else 0 end)    as delivered_orders,
    sum(case when so.is_late_delivery then 1 else 0 end) as late_deliveries,
    round(
        100.0 * sum(case when so.is_late_delivery then 1 else 0 end)
        / nullif(count(distinct so.order_id), 0),
        2
    )                                                   as late_delivery_pct,

    round(avg(sr.review_score), 2)                      as avg_review_score,
    sum(case when sr.is_negative_review then 1 else 0 end) as negative_review_count,

    min(so.ordered_at)                                  as first_sale_at,
    max(so.ordered_at)                                  as last_sale_at

from seller_orders so
left join seller_reviews sr on so.seller_id = sr.seller_id
group by 1
