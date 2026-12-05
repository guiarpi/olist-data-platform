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

    -- segment sellers by revenue tier (thresholds: dbt_project.yml vars)
    case
        when p.gross_revenue >= {{ var('tier_platinum_min_revenue') }} then 'platinum'
        when p.gross_revenue >= {{ var('tier_gold_min_revenue') }}     then 'gold'
        when p.gross_revenue >= {{ var('tier_silver_min_revenue') }}   then 'silver'
        else 'bronze'
    end as revenue_tier,

    -- Seller risk status. A rate needs a minimum delivery history to mean
    -- anything, so sellers below the threshold are 'insufficient_history'
    -- rather than silently healthy or at-risk. NULL review/late metrics
    -- (no reviews, or no delivered orders) never trigger the flag on their own.
    case
        when p.delivered_orders < {{ var('at_risk_min_delivered_orders') }}
            then 'insufficient_history'
        when coalesce(p.avg_review_score < {{ var('at_risk_max_avg_review') }}, false)
          or coalesce(p.late_delivery_pct > {{ var('at_risk_min_late_pct') }}, false)
            then 'at_risk'
        else 'healthy'
    end as risk_status,

    -- convenience boolean, never NULL
    (
        p.delivered_orders >= {{ var('at_risk_min_delivered_orders') }}
        and (
            coalesce(p.avg_review_score < {{ var('at_risk_max_avg_review') }}, false)
            or coalesce(p.late_delivery_pct > {{ var('at_risk_min_late_pct') }}, false)
        )
    ) as is_at_risk

from perf p
left join sellers s on p.seller_id = s.seller_id
