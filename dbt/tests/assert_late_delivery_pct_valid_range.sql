-- Singular test: late_delivery_pct is a percentage and must fall in [0, 100].
-- A value outside that range is a structural sign of a fan-out bug in the
-- upstream aggregation, not a legitimate business outlier.

select seller_id, late_delivery_pct
from {{ ref('mart_seller_performance') }}
where late_delivery_pct is not null
  and (late_delivery_pct < 0 or late_delivery_pct > 100)
