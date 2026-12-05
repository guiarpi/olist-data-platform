-- Singular test: total seller revenue (mart_seller_performance) must equal
-- total order GMV (mart_orders) within a small tolerance. These are the
-- same underlying item+freight values sliced two different ways (by
-- seller vs. by order) — a mismatch means a join fan-out or dedup bug
-- upstream. This exact check caught a cartesian-join bug in
-- int_seller_performance.sql that had inflated seller revenue ~2000x.

with seller_total as (
    select sum(gross_revenue) as total from {{ ref('mart_seller_performance') }}
),

order_total as (
    select sum(order_gross_value) as total from {{ ref('mart_orders') }}
)

select
    'seller vs order GMV' as check_name,
    seller_total.total as seller_revenue_total,
    order_total.total as order_gmv_total,
    abs(seller_total.total - order_total.total) as diff
from seller_total, order_total
where abs(seller_total.total - order_total.total) > 1

union all

-- gross_revenue must equal its item + freight split for every seller
select
    'item + freight split' as check_name,
    sum(gross_revenue), sum(item_revenue + freight_revenue),
    abs(sum(gross_revenue) - sum(item_revenue + freight_revenue))
from {{ ref('mart_seller_performance') }}
having abs(sum(gross_revenue) - sum(item_revenue + freight_revenue)) > 0.01
