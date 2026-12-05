-- int_order_reviews.sql
-- Exactly one review per order: the most recent one.
-- 547 orders have more than one review, and review_created_at is date-only,
-- so ties on the latest date are broken by answer timestamp, then review_id,
-- to make the choice deterministic across runs. Used by both the order and
-- seller paths so every mart applies the same rule.

with ranked as (
    select
        *,
        row_number() over (
            partition by order_id
            order by review_created_at desc, review_answered_at desc, review_id desc
        ) as rn
    from {{ ref('stg_reviews') }}
)

select order_id, review_id, review_score, is_negative_review
from ranked
where rn = 1
