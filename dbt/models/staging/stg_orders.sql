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
        case
            when order_delivered_customer_date is not null
             and order_estimated_delivery_date is not null
             and cast(order_delivered_customer_date as timestamp)
               > cast(order_estimated_delivery_date as timestamp)
            then true
            else false
        end as is_late_delivery

    from source
)

select * from renamed
