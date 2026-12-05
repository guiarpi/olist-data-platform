-- Singular test: repeat-buyer segments must contain only repeat buyers, and
-- one-time segments only one-time buyers. The previous frequency-quintile
-- design failed this badly (96% of "loyal" and "at_risk" customers had a
-- single order), because NTILE split tied frequency=1 rows arbitrarily.

select customer_unique_id, frequency, customer_segment
from {{ ref('mart_customer_segments') }}
where (customer_segment in ('champions', 'loyal', 'at_risk') and frequency < 2)
   or (customer_segment in ('recent_one_time', 'cooling_one_time', 'lapsed_high_value', 'lost') and frequency <> 1)
