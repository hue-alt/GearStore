insert into equipment_categories (name)
values ('Cameras');

insert into customers (client_type, phone_number, email_address)
select
    case when g % 4 = 0 then 'BUSINESS' else 'INDIVIDUAL' end,
    '500000' || g,
    'bench' || g || '@example.com'
from generate_series(1, 100) as g;

insert into equipment_models (model_name, manufacturer, category_id, daily_rate, deposit, replacement_value, buffer_hours, technical_documentation)
select
    'Bench Model ' || g,
    case g % 3 when 0 then 'Sony' when 1 then 'Canon' else 'ARRI' end,
    1,
    100 + (g % 500),
    500,
    5000,
    24,
    case when g % 100 = 0 then '{"mount": "PL"}'::jsonb else '{"mount": "E"}'::jsonb end
from generate_series(1, 10000) as g;

insert into equipment_units (model_id, serial_number, inventory_code, location, purchase_date, current_status)
select
    1 + (g % 1000),
    'BENCH-SN-' || g,
    'BENCH-INV-' || g,
    'Regał A' || (1 + (g % 20)),
    date '2024-01-01' + (g % 365),
    'AVAILABLE'
from generate_series(1, 10000) as g;

insert into equipment_units_history (unit_id, status, valid_period)
select
    1 + (g % 1000),
    case when g % 5 = 0 then 'MAINTENANCE' else 'AVAILABLE' end,
    tstzrange(
        '2024-01-01 00:00:00+00'::timestamptz + ((g - 1) / 1000) * interval '15 days',
        '2024-01-01 00:00:00+00'::timestamptz + (((g - 1) / 1000) + 1) * interval '15 days',
        '[)'
    )
from generate_series(1, 50000) as g;

insert into rental_orders (idempotency_key, customer_id, order_status, rental_start, rental_end, hold_expiry_date, required_deposit, rental_cost)
select
    'bench-order-' || g,
    1 + (g % 100),
    case when g % 100 = 0 then 'RESERVED' else 'CLOSED' end,
    '2024-01-01 10:00:00'::timestamp + (g % 900) * interval '1 day',
    '2024-01-03 10:00:00'::timestamp + (g % 900) * interval '1 day',
    case when g % 100 = 0 then now() + ((g % 120) - 90) * interval '1 minute' else null end,
    500,
    1000 + (g % 2000)
from generate_series(1, 100000) as g;

insert into rental_order_items (order_id, unit_id, reservation_start, reservation_end, daily_wage, buffer_hours, allocation_status)
select
    1000 + g,
    1 + (g % 10000),
    case when g <= 500 then '2026-06-01 10:00:00'::timestamp else '2024-01-01 10:00:00'::timestamp + (g % 700) * interval '1 day' end,
    case when g <= 500 then '2026-06-03 10:00:00'::timestamp else '2024-01-03 10:00:00'::timestamp + (g % 700) * interval '1 day' end,
    250,
    24,
    case when g <= 500 then 'RESERVED' else 'RETURNED' end
from generate_series(1, 50000) as g;

insert into operations_history (order_id, idempotency_key, operation_date, amount, payment_method, operation_type)
select
    1000 + (g % 100000),
    'bench-op-' || g,
    '2024-01-01 00:00:00+00'::timestamptz + (g % 1000) * interval '1 day',
    100 + (g % 1000),
    case g % 4 when 0 then 'CARD' when 1 then 'CASH' when 2 then 'BANK_TRANSFER' else 'PAYPAL' end,
    case g % 3 when 0 then 'ADVANCE_PAYMENT' when 1 then 'FINAL_PAYMENT' else 'DEPOSIT_LOCK' end
from generate_series(1, 150000) as g;

analyze;
