drop trigger if exists equipment_categories_status on equipment_categories;
drop trigger if exists equipment_models_status on equipment_models;
drop trigger if exists equipment_units_status on equipment_units;
drop trigger if exists kit_items_status on kit_items;
drop trigger if exists operations_history_status on operations_history;
drop trigger if exists rental_orders_cancel_sync on rental_orders;
drop trigger if exists rental_orders_status on rental_orders;
drop view if exists borrowers;
drop view if exists modelRoiReport;
drop view if exists revenueReport;
drop view if exists reservedButDestroyed;
drop view if exists afterDeadlineRate;
drop view if exists rentalAndReturnOrders;
drop procedure if exists cancel_expired_orders;
drop function if exists close_order;
drop function if exists cancel_order;
drop function if exists checkout_order;
drop function if exists reservation_return;
drop function if exists payment_confirmation;
drop function if exists placeOrder;
drop function if exists equipment_categories_trigger;
drop function if exists equipment_models_trigger;
drop function if exists equipment_units_trigger;
drop function if exists kit_items_trigger;
drop function if exists operations_history_trigger;
drop function if exists rental_orders_cancel_sync_trigger;
drop function if exists rental_orders_trigger;
drop function if exists archivedInspections;
drop function if exists generateCalendar;
drop function if exists getKitItems;
drop function if exists getAvailableUnits;
drop function if exists getTotalRentalCost;
drop table if exists payment_idempotency_keys cascade;
drop table if exists operations_history cascade;
drop table if exists inspections cascade;
drop table if exists order_technicians cascade;
drop table if exists rental_order_items cascade;
drop table if exists rental_orders cascade;
drop table if exists kit_items cascade;
drop table if exists kit_definitions cascade;
drop table if exists equipment_units_history cascade;
drop table if exists equipment_units cascade;
drop table if exists pricing_rules cascade;
drop table if exists equipment_models_history cascade;
drop table if exists equipment_models cascade;
drop table if exists technician_certifications cascade;
drop table if exists technicians cascade;
drop table if exists business_customers cascade;
drop table if exists individual_customers cascade;
drop table if exists customers cascade;
drop table if exists equipment_categories cascade;
drop sequence if exists test_sequence;
do $$
begin
    if exists (select 1 from pg_roles where rolname = 'auditor') then
        revoke all on schema public from auditor;
    end if;
    if exists (select 1 from pg_roles where rolname = 'client') then
        revoke all on schema public from client;
    end if;
    if exists (select 1 from pg_roles where rolname = 'worker') then
        revoke all on schema public from worker;
    end if;
end $$;
drop role if exists auditor, client, worker;

