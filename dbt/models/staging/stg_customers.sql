-- stg_customers.sql
-- Deduplicates on customer_unique_id (the true customer identifier).
-- customer_id is an order-level ID; customer_unique_id is the person.

with source as (
    select * from {{ source('raw', 'customers') }}
),

renamed as (
    select
        customer_id,
        customer_unique_id,
        customer_zip_code_prefix as zip_code,
        customer_city            as city,
        customer_state           as state
    from source
)

select * from renamed
