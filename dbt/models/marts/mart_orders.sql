-- mart_orders.sql
-- The primary analytical table. One row per order.
-- This is what dashboards and ad-hoc analysis should query.

{{
  config(
    materialized = 'table',
    tags = ['core', 'finance', 'operations']
  )
}}

select * from {{ ref('int_orders_enriched') }}
