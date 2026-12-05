-- stg_customers.sql
-- One row per customer_id. In Olist, customer_id is issued per order;
-- customer_unique_id identifies the person and is the key to use for any
-- customer-level analysis (99,441 customer_ids map to 96,096 people).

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
