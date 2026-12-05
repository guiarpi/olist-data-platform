-- Singular test: risk_status/is_at_risk must agree, and no seller may be
-- flagged at-risk without the minimum delivery history (var
-- at_risk_min_delivered_orders). Previously 345 of 545 at-risk sellers had
-- 3 or fewer delivered orders.

select seller_id, delivered_orders, risk_status, is_at_risk
from {{ ref('mart_seller_performance') }}
where (is_at_risk and delivered_orders < {{ var('at_risk_min_delivered_orders') }})
   or (is_at_risk <> (risk_status = 'at_risk'))
