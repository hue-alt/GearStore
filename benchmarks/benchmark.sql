explain (analyze, buffers)
select id, customer_id, rental_cost
from rental_orders
where order_status = 'RESERVED' and hold_expiry_date < now();

explain (analyze, buffers)
select * from operations_history
where order_id = 1500 and operation_type = 'ADVANCE_PAYMENT';

explain (analyze, buffers)
select id, model_name from equipment_models
where technical_documentation @> '{"mount": "PL"}';

explain (analyze, buffers)
select * from equipment_units_history
where unit_id = 10 and valid_period @> '2025-06-01 12:00:00+00'::timestamptz;

explain (analyze, buffers)
select * from getAvailableUnits('2026-06-01 10:00:00', '2026-06-03 10:00:00')
where model_id = 5;
