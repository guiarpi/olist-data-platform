-- Singular test: flags orders where total payments differ from the item +
-- freight total (order_gross_value) by more than 1 currency unit.
--
-- On the full dataset this surfaces ~250 orders (~0.25%) — a known
-- characteristic of Olist data (vouchers and split/partial payments cause
-- small reconciliation gaps), not a pipeline bug. Set to warn rather than
-- fail so it's visible without blocking the build; investigate further if
-- the warning count jumps meaningfully between runs.

{{ config(severity = 'warn') }}

select
    order_id,
    order_gross_value,
    payment_total,
    abs(order_gross_value - payment_total) as diff
from {{ ref('mart_orders') }}
where payment_total is not null
  and order_gross_value is not null
  and abs(order_gross_value - payment_total) > 1
