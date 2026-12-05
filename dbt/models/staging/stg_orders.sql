-- stg_orders.sql
-- Cleans and standardises the raw orders table.
-- One row per order. Casts timestamps, renames for clarity.

with source as (
    select * from {{ source('raw', 'orders') }}
),

renamed as (
    select
        order_id,
        customer_id,
        order_status,

        -- timestamp casts
        cast(order_purchase_timestamp   as timestamp) as ordered_at,
        cast(order_approved_at          as timestamp) as approved_at,
        cast(order_delivered_carrier_date as timestamp) as shipped_at,
        cast(order_delivered_customer_date as timestamp) as delivered_at,
        cast(order_estimated_delivery_date as timestamp) as estimated_delivery_at,

        -- derived flags
        case when order_status = 'delivered' then true else false end as is_delivered,

        -- Late = delivered on a calendar day after the estimated delivery
        -- date. The estimate is a date (stored at 00:00), so it is compared
        -- as a date: an order delivered at 15:00 on the estimated day is on
        -- time. (A timestamp comparison previously counted those as late,
        -- 1,292 orders, inflating the late rate from 6.77% to 8.11%.)
        -- Only delivered orders can be late.
        case
            when order_status = 'delivered'
             and order_delivered_customer_date is not null
             and order_estimated_delivery_date is not null
             and cast(order_delivered_customer_date as date)
               > cast(order_estimated_delivery_date as date)
            then true
            else false
        end as is_late_delivery

    from source
)

select * from renamed
