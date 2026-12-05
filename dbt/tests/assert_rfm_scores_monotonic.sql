-- Singular test: sanity-checks the direction of the RFM quintile scores.
-- "5 = best" should mean: r_score 5 has the *lowest* avg recency_days,
-- f_score 5 has the *highest* avg frequency, m_score 5 has the *highest*
-- avg monetary_value. This exact check caught an inverted NTILE direction
-- that had all three scores backwards (e.g. "champions" averaging lower
-- spend than "loyal").
--
-- Fails if the average underlying value is not *strictly* monotonic in the
-- expected direction across buckets. Strict, because a non-strict check
-- passed even when frequency buckets 1-4 were all identical (avg 1.0 order)
-- due to tied values being split arbitrarily.

with r as (
    select r_score as bucket, avg(recency_days) as avg_value
    from {{ ref('mart_customer_segments') }}
    group by 1
),
r_check as (
    select bucket, avg_value,
        lag(avg_value) over (order by bucket) as prev_value
    from r
)
select 'r_score' as dimension, bucket, avg_value, prev_value
from r_check
where prev_value is not null and avg_value >= prev_value  -- recency should decrease as bucket increases

union all

select 'f_score', bucket, avg_value, prev_value
from (
    select bucket, avg_value, lag(avg_value) over (order by bucket) as prev_value
    from (
        select f_score as bucket, avg(frequency) as avg_value
        from {{ ref('mart_customer_segments') }}
        group by 1
    )
)
where prev_value is not null and avg_value <= prev_value  -- frequency should increase as bucket increases

union all

select 'm_score', bucket, avg_value, prev_value
from (
    select bucket, avg_value, lag(avg_value) over (order by bucket) as prev_value
    from (
        select m_score as bucket, avg(monetary_value) as avg_value
        from {{ ref('mart_customer_segments') }}
        group by 1
    )
)
where prev_value is not null and avg_value <= prev_value  -- monetary value should increase as bucket increases
