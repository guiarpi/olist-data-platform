-- mart_customer_segments.sql
-- RFM (Recency, Frequency, Monetary) segmentation at customer_unique_id grain.
-- Segments customers into strategic buckets for retention and marketing analysis.

{{
  config(
    materialized = 'table',
    tags = ['core', 'customers', 'segmentation']
  )
}}

with orders as (
    select * from {{ ref('int_orders_enriched') }}
    where is_delivered = true
),

rfm_raw as (
    select
        customer_unique_id,

        -- Recency: days since last order (lower = better)
        datediff(
            'day',
            max(ordered_at),
            (select max(ordered_at) from {{ ref('int_orders_enriched') }})
        ) as recency_days,

        -- Frequency: number of orders
        count(distinct order_id) as frequency,

        -- Monetary: total spend
        sum(payment_total) as monetary_value,

        -- Extra context
        avg(review_score)                          as avg_review_score,
        sum(case when is_late_delivery then 1 else 0 end) as late_deliveries_experienced,
        min(ordered_at)                            as first_order_at,
        max(ordered_at)                            as last_order_at

    from orders
    group by 1
),

rfm_scored as (
    select
        *,
        -- Quintile scores 1-5, 5 = best. NTILE assigns bucket 1 to the
        -- first rows in ORDER BY sequence and bucket 5 to the last, so to
        -- get "5 = best" the *worst* values must sort first in each ORDER
        -- BY: largest recency_days (longest since last order) first for
        -- r_score, smallest frequency/monetary first for f_score/m_score.
        ntile(5) over (order by recency_days desc)   as r_score,
        ntile(5) over (order by frequency asc)       as f_score,
        ntile(5) over (order by monetary_value asc)  as m_score
    from rfm_raw
)

select
    customer_unique_id,
    recency_days,
    frequency,
    round(monetary_value, 2)  as monetary_value,
    r_score,
    f_score,
    m_score,
    (r_score + f_score + m_score) as rfm_total,

    -- Business segment labels
    case
        when r_score >= 4 and f_score >= 4 and m_score >= 4 then 'champions'
        when r_score >= 3 and f_score >= 3                   then 'loyal'
        when r_score >= 4 and f_score <= 2                   then 'promising'
        when r_score <= 2 and f_score >= 3                   then 'at_risk'
        when r_score <= 2 and f_score <= 2                   then 'lost'
        else 'potential_loyalist'
    end as customer_segment,

    round(avg_review_score, 2) as avg_review_score,
    late_deliveries_experienced,
    first_order_at,
    last_order_at

from rfm_scored
