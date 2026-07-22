-- mart_seller_performance.sql
-- Seller-level aggregated metrics.
-- Joins with seller geography from stg_sellers.

{{
  config(
    materialized = 'table',
    tags = ['core', 'sellers']
  )
}}

with perf as (
    select * from {{ ref('int_seller_performance') }}
),

sellers as (
    select * from {{ ref('stg_sellers') }}
)

select
    p.*,
    s.city   as seller_city,
    s.state  as seller_state,

    -- segment sellers by revenue tier
    case
        when p.gross_revenue >= 50000 then 'platinum'
        when p.gross_revenue >= 10000 then 'gold'
        when p.gross_revenue >= 1000  then 'silver'
        else 'bronze'
    end as revenue_tier,

    -- flag underperforming sellers
    case
        when p.avg_review_score < 3.0 or p.late_delivery_pct > 20 then true
        else false
    end as is_at_risk

from perf p
left join sellers s on p.seller_id = s.seller_id
