-- stg_payments.sql
-- Multiple payment rows per order (installments / split payments).

with source as (
    select * from {{ source('raw', 'order_payments') }}
),

renamed as (
    select
        order_id,
        payment_sequential                      as payment_seq,
        payment_type,
        cast(payment_installments as integer)   as installments,
        cast(payment_value as decimal(10, 2))   as payment_amount
    from source
)

select * from renamed
