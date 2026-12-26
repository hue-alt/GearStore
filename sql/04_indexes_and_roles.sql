create index if not exists idx_equipment_units_model_id on equipment_units (model_id);
create index if not exists idx_equipment_models_category_id on equipment_models (category_id);
create index if not exists idx_kit_items_kit_id on kit_items (kit_id);
create index if not exists idx_kit_items_subkit_id on kit_items (subkit_id);
create index if not exists idx_rental_orders_customer_id on rental_orders (customer_id);
create index if not exists idx_rental_order_items_unit_id on rental_order_items (unit_id);
create index if not exists idx_order_technicians_order_id on order_technicians (order_id);
create index if not exists idx_inspections_order_id on inspections (order_id);
create index if not exists idx_inspections_unit_id on inspections (unit_id);


create index if not exists idx_operations_history_order_id on operations_history (order_id, operation_type);
create index if not exists idx_rental_orders_end_status on rental_orders (order_status, rental_end);

create index if not exists idx_equipment_models_tech_doc on equipment_models using gin (technical_documentation);
create index if not exists idx_equipment_models_history_period on equipment_models_history using gist (model_id, valid_period);
create index if not exists idx_equipment_units_history_period on equipment_units_history using gist (unit_id, valid_period);
create index if not exists idx_rental_orders_reserved_hold on rental_orders (hold_expiry_date) include (customer_id, rental_cost) where order_status = 'RESERVED';


do $$
begin
    if not exists (select 1 from pg_roles where rolname = 'auditor') then
        create role auditor;
    end if;
end $$;

do $$
begin
    if not exists (select 1 from pg_roles where rolname = 'client') then
        create role client;
    end if;
end $$;


do $$
 begin
     if not exists(select 1 from pg_roles where rolname = 'worker') then
         create role worker;
     end if;
end;
$$;

revoke all on all tables in schema public from public;
revoke all on all sequences in schema public from public;
revoke all on all routines in schema public from public;

alter function placeOrder(int, timestamp, timestamp, text, jsonb, jsonb) security definer set search_path = public;
alter function payment_confirmation(int, numeric, text, text, text) security definer set search_path = public;
alter function reservation_return(int, text, jsonb, timestamptz) security definer set search_path = public;
alter procedure cancel_expired_orders() security definer set search_path = public;
alter function equipment_units_trigger() security definer set search_path = public;
alter function rental_orders_trigger() security definer set search_path = public;

grant usage on schema public to auditor, client, worker;

grant select on equipment_categories, equipment_models, equipment_units, kit_definitions, kit_items, pricing_rules, technicians, technician_certifications to client;
grant select, insert, update on customers, individual_customers, business_customers to client;
grant select, update on rental_orders, rental_order_items, order_technicians to client;
grant select on operations_history to client;
grant usage, select on all sequences in schema public to client;
grant execute on function getKitItems(int), getAvailableUnits(timestamp, timestamp), getTotalRentalCost(numeric, int, numeric), placeOrder(int, timestamp, timestamp, text, jsonb, jsonb),
payment_confirmation(int, numeric, text, text, text) to client;
grant execute on procedure cancel_expired_orders() to client;

grant select on equipment_categories, equipment_models, equipment_units, kit_definitions, kit_items, technicians, technician_certifications,
rental_orders, rental_order_items, order_technicians, inspections to worker;
grant select on rentalAndReturnOrders, afterDeadlineRate, reservedButDestroyed to worker;
grant update on equipment_units, rental_orders, rental_order_items, order_technicians to worker;
grant insert on inspections to worker;
grant usage, select on all sequences in schema public to worker;
grant execute on function getKitItems(int), getAvailableUnits(timestamp, timestamp), archivedInspections(int, timestamptz), reservation_return(int, text, jsonb, timestamptz) to worker;

grant select on revenueReport, modelRoiReport, borrowers, afterDeadlineRate, reservedButDestroyed, rentalAndReturnOrders to auditor;
grant select on operations_history, inspections, equipment_models_history, equipment_units_history, rental_orders, rental_order_items, order_technicians,
customers, business_customers, individual_customers, equipment_models, equipment_units, equipment_categories, kit_definitions, kit_items,
pricing_rules, technicians, technician_certifications to auditor;
grant execute on function generateCalendar(date, date), archivedInspections(int, timestamptz) to auditor;
