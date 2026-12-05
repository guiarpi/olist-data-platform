-- mart_customer_segments.sql
-- RFM (Recency, Frequency, Monetary) segmentation at customer_unique_id grain,
-- built on delivered orders only.
--
-- Design note: 97% of customers in this dataset placed exactly one order.
-- A frequency *quintile* is meaningless on that distribution: NTILE has to
-- split tens of thousands of tied "1 order" rows across buckets arbitrarily,
-- which made segment membership random and different on every rebuild.
-- So frequency is scored on fixed bins (1 / 2 / 3+ orders) and the segments
-- split first on repeat vs one-time buyers, then on recency (and spend, for
-- lapsed one-time buyers). Recency and monetary remain quintiles 1-5,
-- 5 = best, with customer_unique_id as a tie-breaker so scores are deterministic.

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

anchor as (
    -- "today" for recency = the last delivered order in the dataset, so the
    -- most recent customer has recency 0 (anchoring on any-status orders
    -- would add ~49 days from a trailing canceled order)
    select max(ordered_at) as anchor_at from orders
),

rfm_raw as (
    select
        customer_unique_id,

        -- Recency: days since last delivered order (lower = better)
        datediff('day', max(ordered_at), (select anchor_at from anchor)) as recency_days,

        -- Frequency: number of delivered orders
        count(distinct order_id) as frequency,

        -- Monetary: delivered order value (items + freight), consistent with
        -- the GMV definition used across the marts
        sum(coalesce(order_gross_value, 0)) as monetary_value,

        -- Extra context
        avg(review_score)                            as avg_review_score,
        count(*) filter (where is_late_delivery)     as late_deliveries_experienced,
        min(ordered_at)                              as first_order_at,
        max(ordered_at)                              as last_order_at

    from orders
    group by 1
),

rfm_scored as (
    select
        *,
        -- NTILE assigns bucket 1 to the first rows in ORDER BY sequence, so
        -- the *worst* values sort first to get "5 = best".
        ntile(5) over (order by recency_days desc, customer_unique_id)  as r_score,
        ntile(5) over (order by monetary_value asc, customer_unique_id) as m_score,
        case
            when frequency >= 3 then 3
            when frequency = 2  then 2
            else 1
        end as f_score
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
    frequency >= 2            as is_repeat_customer,

    -- Business segment labels
    case
        -- repeat buyers (~3% of customers)
        when frequency >= 2 and r_score >= 4 then 'champions'          -- repeat, bought recently
        when frequency >= 2 and r_score = 3  then 'loyal'              -- repeat, mid recency
        when frequency >= 2                  then 'at_risk'            -- repeat, going quiet
        -- one-time buyers (~97%): the second-order conversion opportunity
        when r_score >= 4                    then 'recent_one_time'    -- first order in the last ~6 months
        when r_score = 3                     then 'cooling_one_time'
        when m_score >= 4                    then 'lapsed_high_value'  -- old, but spent in the top 40%
        else 'lost'
    end as customer_segment,

    round(avg_review_score, 2) as avg_review_score,
    late_deliveries_experienced,
    first_order_at,
    last_order_at

from rfm_scored
