update equipment_categories set parent_id = 1 where id = 1;

insert into customers (client_type, phone_number, email_address)
values ('VIP', '111111111', 'vip.test@gmail.com');

insert into customers (client_type, phone_number, email_address, discount_rate)
values ('INDIVIDUAL', '222222222', 'rabat.test@gmail.com', 55.00);

update business_customers set credit_limit = -100.00 where customer_id = 2;

insert into customers (client_type, phone_number, email_address)
values ('BUSINESS', '333333333', 'firma2.test@gmail.com');

insert into business_customers (customer_id, company_name, nip_number, company_address, credit_limit, deferred_payment_days)
values ((select id from customers where email_address = 'firma2.test@gmail.com'), 'Druga Firma Sp. z o.o.', '1234567890', 'ul. Krótka 5', 1000.00, 7);

insert into technicians (first_name, last_name, email_address, hourly_wage)
values ('Marek', 'Test', 'marek.zero@gmail.com', 0);

insert into technician_certifications (technician_id, category_id, obtaining_certificate_date, certificate_valid_date)
values (2, 1, '2025-06-01', '2025-05-01');

insert into technician_certifications (technician_id, category_id, obtaining_certificate_date, certificate_valid_date)
values (1, 1, '2025-07-01', '2027-07-01');

insert into customers (client_type, phone_number, email_address)
values ('INDIVIDUAL', '444444444', 'klient2.test@gmail.com');

insert into individual_customers (clients_id, first_name, last_name, document_series)
values ((select id from customers where email_address = 'klient2.test@gmail.com'), 'Tomasz', 'Test', 'ABC123456');

delete from customers where id = 1;
select * from individual_customers where clients_id = 1;

delete from equipment_categories where id = 1;

insert into customers (client_type, phone_number, email_address)
values ('INDIVIDUAL', '999888777', 'studiofilm@gmail.com');

insert into equipment_models (model_name, manufacturer, category_id, daily_rate, deposit, replacement_value, buffer_hours)
values ('Kamera Sony FX6', 'Sony', 3, 500.00, 1000.00, 5000.00, 12);

insert into equipment_models (model_name, manufacturer, category_id, daily_rate, deposit, replacement_value, buffer_hours)
values ('Błędna stawka', 'Sony', 3, 0, 100.00, 500.00, 12);

insert into equipment_models (model_name, manufacturer, category_id, daily_rate, deposit, replacement_value, buffer_hours)
values ('Za niska wartość odtw.', 'Sony', 3, 500.00, 100.00, 400.00, 12);

insert into equipment_models (model_name, manufacturer, category_id, daily_rate, deposit, replacement_value, buffer_hours)
values ('Nieznana kategoria', 'Sony', 999, 500.00, 100.00, 1000.00, 12);

insert into equipment_models_history (model_id, daily_rate, deposit, replacement_value, buffer_hours, valid_period)
values (999, 100.00, 50.00, 500.00, 12, '[2025-01-01 00:00:00+00,)'::tstzrange);

insert into equipment_models_history (model_id, daily_rate, deposit, replacement_value, buffer_hours, valid_period)
values (1, 500.00, 100.00, 400.00, -1, '[2025-01-01 00:00:00+00,)'::tstzrange);

insert into pricing_rules (min_days, max_days, discount_rate)
values (10, 5, 10.00);

insert into pricing_rules (min_days, max_days, discount_rate)
values (1, 3, 60.00);

insert into equipment_units (model_id, serial_number, inventory_code, location, purchase_date, current_status)
values (1, 'SN123456', 'INV-TEST-1', 'Regał A1', '2025-05-01', 'AVAILABLE');

insert into equipment_units (model_id, serial_number, inventory_code, location, purchase_date, current_status)
values (1, 'SN-TEST-1', 'INV-CAM-001', 'Regał A1', '2025-05-01', 'AVAILABLE');

insert into equipment_units (model_id, serial_number, inventory_code, location, purchase_date, current_status)
values (1, 'SN-TEST-2', 'INV-TEST-2', 'Regał A1', '2025-05-01', 'RENTED');

insert into equipment_units_history (unit_id, status, valid_period)
values (999, 'AVAILABLE', '[2025-05-01 00:00:00+00,)'::tstzrange);

insert into equipment_units_history (unit_id, status, valid_period)
values (1, 'BROKEN', '[2025-05-01 00:00:00+00,)'::tstzrange);

insert into kit_definitions (kit_name, discount_rate)
values ('Zestaw filmowy', 10.00);

insert into kit_definitions (kit_name, discount_rate)
values ('Zły rabat zestawu', 75.00);

insert into kit_items (kit_id, model_id, subkit_id, quantity)
values (1, 1, null, 0);

insert into kit_items (kit_id, model_id, subkit_id, quantity)
values (1, null, null, 1);

insert into kit_items (kit_id, model_id, subkit_id, quantity)
values (1, 1, 2, 1);

insert into kit_items (kit_id, model_id, subkit_id, quantity)
values (1, null, 1, 1);

insert into rental_orders (idempotency_key, customer_id, pricing_id, order_status, rental_start, rental_end, required_deposit, rental_cost)
values ('req-sample-1001', 2, null, 'RESERVED', '2026-07-01 10:00:00', '2026-07-02 10:00:00', 1000.00, 500.00);

insert into rental_orders (idempotency_key, customer_id, pricing_id, order_status, rental_start, rental_end, required_deposit, rental_cost)
values ('req-test-status', 2, null, 'UNKNOWN', '2026-07-01 10:00:00', '2026-07-02 10:00:00', 1000.00, 500.00);

insert into rental_orders (idempotency_key, customer_id, pricing_id, order_status, rental_start, rental_end, required_deposit, rental_cost)
values ('req-test-dates', 2, null, 'RESERVED', '2026-07-05 10:00:00', '2026-07-02 10:00:00', 1000.00, 500.00);

insert into rental_orders (idempotency_key, customer_id, pricing_id, order_status, rental_start, rental_end, actual_start, actual_end, required_deposit, rental_cost)
values ('req-test-actual', 2, null, 'RETURNED', '2026-07-01 10:00:00', '2026-07-02 10:00:00', null, '2026-07-02 12:00:00+02', 1000.00, 500.00);

insert into rental_order_items (order_id, unit_id, reservation_start, reservation_end, daily_wage, buffer_hours, allocation_status)
values (1001, 1, '2026-07-01 10:00:00', '2026-07-02 10:00:00', 650.00, 24, 'RESERVED');

insert into rental_orders (idempotency_key, customer_id, pricing_id, order_status, rental_start, rental_end, required_deposit, rental_cost)
values ('req-test-overlap', 2, null, 'RESERVED', '2026-06-11 10:00:00', '2026-06-14 10:00:00', 3000.00, 1300.00);

insert into rental_order_items (order_id, unit_id, reservation_start, reservation_end, daily_wage, buffer_hours, allocation_status)
values ((select id from rental_orders where idempotency_key = 'req-test-overlap'), 1, '2026-06-11 10:00:00', '2026-06-11 18:00:00', 650.00, 24, 'RESERVED');

insert into rental_order_items (order_id, unit_id, reservation_start, reservation_end, daily_wage, buffer_hours, allocation_status)
values ((select id from rental_orders where idempotency_key = 'req-test-overlap'), 1, '2026-06-12 18:00:00', '2026-06-14 10:00:00', 650.00, 24, 'RESERVED');

insert into order_technicians (order_id, technician_id, category_id, duty_period, hourly_wage, booking_status)
values ((select id from rental_orders where idempotency_key = 'req-test-overlap'), 1, 1, '[2026-06-11 10:00:00, 2026-06-11 14:00:00)'::tsrange, 120.50, 'RESERVED');

insert into order_technicians (order_id, technician_id, category_id, duty_period, hourly_wage, booking_status)
values (1000, 1, 1, '[2026-07-01 10:00:00, 2026-07-01 14:00:00)'::tsrange, 120.50, 'BUSY');

insert into order_technicians (order_id, technician_id, category_id, duty_period, hourly_wage, booking_status)
values (1000, 1, 1, 'empty'::tsrange, 120.50, 'RESERVED');

insert into inspections (order_id, unit_id, inspection_type, inspection_date, inspector_name, assessment, fine)
values (1000, 1, 'AUDIT', '2026-05-05 09:00:00+00', 'Marek Magazynier', 'OK', 0.00);

insert into inspections (order_id, unit_id, inspection_type, inspection_date, inspector_name, assessment, fine)
values (1000, 1, 'CHECK_IN', '2026-05-05 09:00:00+00', 'Marek Magazynier', 'BROKEN', 0.00);

insert into inspections (order_id, unit_id, inspection_type, inspection_date, inspector_name, assessment, fine)
values (1000, 1, 'CHECK_IN', '2026-05-05 09:00:00+00', 'Marek Magazynier', 'DAMAGED', -50.00);

insert into inspections (order_id, unit_id, inspection_type, inspection_date, inspector_name, assessment, fine)
values (9999, 1, 'CHECK_IN', '2026-05-05 09:00:00+00', 'Marek Magazynier', 'OK', 0.00);

insert into inspections (order_id, unit_id, inspection_type, inspection_date, inspector_name, assessment, fine)
values (1000, 999, 'CHECK_IN', '2026-05-05 09:00:00+00', 'Marek Magazynier', 'OK', 0.00);

insert into operations_history (order_id, idempotency_key, operation_date, amount, payment_method, operation_type)
values (1000, 'pay-2026-001', '2026-05-01 08:02:00+00', 3200.00, 'CARD', 'DEPOSIT_LOCK');

insert into operations_history (order_id, idempotency_key, operation_date, amount, payment_method, operation_type)
values (1000, 'pay-test-zero', '2026-05-05 09:00:00+00', 0.00, 'CARD', 'ADVANCE_PAYMENT');

insert into operations_history (order_id, idempotency_key, operation_date, amount, payment_method, operation_type)
values (1000, 'pay-test-neg', '2026-05-05 09:00:00+00', -100.00, 'CARD', 'ADVANCE_PAYMENT');

insert into operations_history (order_id, idempotency_key, operation_date, amount, payment_method, operation_type)
values (1000, 'pay-test-method', '2026-05-05 09:00:00+00', 100.00, 'CRYPTO', 'ADVANCE_PAYMENT');

insert into operations_history (order_id, idempotency_key, operation_date, amount, payment_method, operation_type)
values (1000, 'pay-test-type', '2026-05-05 09:00:00+00', 100.00, 'CARD', 'BONUS');

insert into operations_history (order_id, idempotency_key, operation_date, amount, payment_method, operation_type)
values (9999, 'pay-test-fk', '2026-05-05 09:00:00+00', 100.00, 'CARD', 'ADVANCE_PAYMENT');

select * from getKitItems(2);
select * from getKitItems(4);
select * from getKitItems(3);
select * from getAvailableUnits('2026-06-12 12:00:00', '2026-06-14 12:00:00');
select * from getAvailableUnits('2026-06-13 10:00:00', '2026-06-15 10:00:00');
select getTotalRentalCost(650.00, 5, 10.00);
select * from rentalAndReturnOrders;
select * from afterDeadlineRate;
select * from reservedButDestroyed;

select * from revenueReport;
select * from modelRoiReport;
select * from generateCalendar('2026-08-01', '2026-08-12');
select * from borrowers;
select * from archivedInspections(1, '2025-04-15 12:00:00+00');
select * from archivedInspections(1, '2025-06-01 00:00:00+00');
select * from archivedInspections(2, '2025-05-01 12:00:00+00');
select * from archivedInspections(3, '2025-09-01 12:00:00+00');

update rental_orders set order_status = 'RESERVED' where id = 1006;
update rental_orders set order_status = 'CONFIRMED' where id = 1007;
update rental_orders set order_status = 'RESERVED' where id = 1008;
update rental_orders set order_status = 'CHECKED_OUT' where id = 1001;
update rental_orders set order_status = 'RESERVED' where id = 1003;

insert into rental_orders (idempotency_key, customer_id, pricing_id, order_status, rental_start, rental_end, required_deposit, rental_cost)
values ('req-test-b2c-noconfirm', 3, 1, 'RESERVED', '2026-09-01 10:00:00', '2026-09-03 10:00:00', 200.00, 500.00);
update rental_orders set order_status = 'CONFIRMED' where idempotency_key = 'req-test-b2c-noconfirm';

insert into rental_orders (idempotency_key, customer_id, pricing_id, order_status, rental_start, rental_end, required_deposit, rental_cost)
values ('req-test-b2b-ok', 2, 1, 'RESERVED', '2026-09-05 10:00:00', '2026-09-07 10:00:00', 0.00, 1000.00);
update rental_orders set order_status = 'CONFIRMED' where idempotency_key = 'req-test-b2b-ok';

insert into rental_orders (idempotency_key, customer_id, pricing_id, order_status, rental_start, rental_end, required_deposit, rental_cost)
values ('req-test-b2b-limit', 2, 1, 'RESERVED', '2026-09-10 10:00:00', '2026-09-12 10:00:00', 0.00, 25000.00);
update rental_orders set order_status = 'CONFIRMED' where idempotency_key = 'req-test-b2b-limit';

update operations_history set amount = 9999.00 where idempotency_key = 'pay-2026-001';
delete from operations_history where idempotency_key = 'pay-2026-001';

insert into kit_items (kit_id, model_id, subkit_id, quantity) values (1, null, 2, 1);
insert into kit_items (kit_id, model_id, subkit_id, quantity) values (3, null, 2, 1);
insert into kit_items (kit_id, model_id, subkit_id, quantity) values (1, null, 3, 1);

update equipment_units set current_status = 'MAINTENANCE' where id = 2;
select * from equipment_units_history where unit_id = 2 order by id;

update equipment_models set daily_rate = 700.00 where id = 1;
select * from equipment_models_history where model_id = 1 order by id;

select placeOrder(1, '2026-12-28 10:00:00', '2026-12-30 10:00:00', 'lab8-order-1',
                  '[{"kit_id": 1, "quantity": 1}]'::jsonb,
                  '[{"technician_id": 1, "category_id": 1}]'::jsonb);
select placeOrder(1, '2026-12-28 10:00:00', '2026-12-30 10:00:00', 'lab8-order-1',
                  '[{"kit_id": 1, "quantity": 1}]'::jsonb,
                  '[{"technician_id": 1, "category_id": 1}]'::jsonb);
select * from rental_orders where idempotency_key = 'lab8-order-1';
select * from rental_order_items where order_id = (select id from rental_orders where idempotency_key = 'lab8-order-1');
select * from order_technicians where order_id = (select id from rental_orders where idempotency_key = 'lab8-order-1');

select placeOrder(4, '2026-12-28 10:00:00', '2026-12-30 10:00:00', 'lab8-blocked', '[{"model_id": 5, "quantity": 1}]'::jsonb);
select placeOrder(1, '2026-12-28 10:00:00', '2026-12-30 10:00:00', 'lab8-inactive-kit', '[{"kit_id": 3, "quantity": 1}]'::jsonb);
select placeOrder(1, '2026-12-28 10:00:00', '2026-12-30 10:00:00', 'lab8-no-units', '[{"model_id": 5, "quantity": 2}]'::jsonb);
select placeOrder(1, '2026-12-28 10:00:00', '2026-12-30 10:00:00', 'lab8-tech-inactive', '[{"model_id": 5, "quantity": 1}]'::jsonb, '[{"technician_id": 3, "category_id": 4}]'::jsonb);
select placeOrder(1, '2026-12-28 10:00:00', '2026-12-30 10:00:00', 'lab8-tech-expired-cert', '[{"model_id": 5, "quantity": 1}]'::jsonb, '[{"technician_id": 2, "category_id": 3}]'::jsonb);
select placeOrder(1, '2026-12-28 10:00:00', '2026-12-30 10:00:00', 'lab8-tech-conflict', '[{"model_id": 5, "quantity": 1}]'::jsonb, '[{"technician_id": 1, "category_id": 1}]'::jsonb);

select payment_confirmation((select id from rental_orders where idempotency_key = 'lab8-order-1'), 100.00, 'CARD', 'ADVANCE_PAYMENT', 'lab8-pay-1');
select order_status from rental_orders where idempotency_key = 'lab8-order-1';
select payment_confirmation((select id from rental_orders where idempotency_key = 'lab8-order-1'), 3000.00, 'BANK_TRANSFER', 'ADVANCE_PAYMENT', 'lab8-pay-2');
select payment_confirmation((select id from rental_orders where idempotency_key = 'lab8-order-1'), 3000.00, 'BANK_TRANSFER', 'ADVANCE_PAYMENT', 'lab8-pay-2');
select order_status from rental_orders where idempotency_key = 'lab8-order-1';
select * from operations_history where idempotency_key in ('lab8-pay-1', 'lab8-pay-2');
select payment_confirmation(1007, 100.00, 'CARD', 'ADVANCE_PAYMENT', 'lab8-pay-cancelled');

select reservation_return(1003, 'Marek Magazynier',
                          '[{"unit_id": 1, "assessment": "DAMAGED", "fine": 500.00, "notes": {"opis": "pęknięty ekran"}}]'::jsonb);
select order_status, actual_start, actual_end from rental_orders where id = 1003;
select current_status from equipment_units where id = 1;
select * from equipment_units_history where unit_id = 1 order by id;
select * from inspections where order_id = 1003;
select * from operations_history where order_id = 1003;
select reservation_return(1003, 'Marek Magazynier');

select placeOrder(3, '2027-01-15 10:00:00', '2027-01-17 10:00:00', 'lab8-expire-test',
                  '[{"model_id": 5, "quantity": 1}]'::jsonb,
                  '[{"technician_id": 2, "category_id": 2}]'::jsonb);
update rental_orders
set hold_expiry_date = current_timestamp - interval '1 hour'
where idempotency_key = 'lab8-expire-test';
call cancel_expired_orders();
select order_status from rental_orders where idempotency_key = 'lab8-expire-test';
select allocation_status from rental_order_items where order_id = (select id from rental_orders where idempotency_key = 'lab8-expire-test');
select booking_status from order_technicians where order_id = (select id from rental_orders where idempotency_key = 'lab8-expire-test');
select placeOrder(3, '2027-01-15 10:00:00', '2027-01-17 10:00:00', 'lab8-after-expire',
                  '[{"model_id": 5, "quantity": 1}]'::jsonb,
                  '[{"technician_id": 2, "category_id": 2}]'::jsonb);
