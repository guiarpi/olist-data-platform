-- Singular test: lateness is only defined for delivered orders with both a
-- delivery date and an estimate, and only when delivery fell on a later day.

select order_id, order_status, delivered_at, estimated_delivery_at
from {{ ref('mart_orders') }}
where is_late_delivery
  and (
      not is_delivered
      or delivered_at is null
      or estimated_delivery_at is null
      or cast(delivered_at as date) <= cast(estimated_delivery_at as date)
  )
