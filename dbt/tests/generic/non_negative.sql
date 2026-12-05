{% test non_negative(model, column_name) %}
-- Generic test: fails on any row where the column is negative.
select {{ column_name }}
from {{ model }}
where {{ column_name }} < 0
{% endtest %}
