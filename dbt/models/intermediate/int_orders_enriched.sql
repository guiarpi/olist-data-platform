-- int_orders_enriched.sql
-- Joins orders with items, payments, reviews, and customers into one wide model.
-- Used as the base for the orders mart.
-- Materialized as ephemeral (inline CTE) — no extra table created.

with orders as (
    select * from {{ ref('stg_orders') }}
),

items_agg as (
    select
        order_id,
        count(*)                        as item_count,
        sum(item_price)                 as items_subtotal,
        sum(freight_value)              as freight_total,
        sum(total_item_value)           as order_gross_value,
        count(distinct seller_id)       as seller_count
    from {{ ref('stg_order_items') }}
    group by 1
),

payments_agg as (
    select
        order_id,
        sum(payment_amount)             as payment_total,
        count(distinct payment_type)    as payment_method_count,
        max(installments)               as max_installments
    from {{ ref('stg_payments') }}
    group by 1
),

reviews as (
    -- take the most recent review per order if multiple
    select order_id, review_score, is_negative_review
    from (
        select *,
            row_number() over (partition by order_id order by review_created_at desc) as rn
        from {{ ref('stg_reviews') }}
    )
    where rn = 1
),

customers as (
    select * from {{ ref('stg_customers') }}
)

select
    o.order_id,
    o.customer_id,
    c.customer_unique_id,
    c.state   as customer_state,
    c.city    as customer_city,

    o.order_status,
    o.is_delivered,
    o.is_late_delivery,

    o.ordered_at,
    o.approved_at,
    o.shipped_at,
    o.delivered_at,
    o.estimated_delivery_at,

    -- lead time calculations (in days)
    datediff('day', o.ordered_at, o.delivered_at)           as days_to_deliver,
    datediff('day', o.ordered_at, o.estimated_delivery_at)  as estimated_delivery_days,

    i.item_count,
    i.items_subtotal,
    i.freight_total,
    i.order_gross_value,
    i.seller_count,

    p.payment_total,
    p.payment_method_count,
    p.max_installments,

    r.review_score,
    r.is_negative_review

from orders o
left join items_agg      i on o.order_id = i.order_id
left join payments_agg   p on o.order_id = p.order_id
left join reviews        r on o.order_id = r.order_id
left join customers      c on o.customer_id = c.customer_id
