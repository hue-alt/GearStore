create or replace function rental_orders_trigger()
returns trigger
language plpgsql
as $$
    declare
        p_paid numeric;
        p_client_type text;
        p_blocked boolean;
        p_credit_limit numeric;
        p_total_cost numeric;
        p_total_paid numeric;
    begin
        if old.order_status = new.order_status then
            return new;
        end if;

        if old.order_status = 'CLOSED' or old.order_status = 'CANCELLED' or old.order_status = 'EXPIRED' then
            raise exception 'Cannot change order_status from % to %', old.order_status, new.order_status;
        end if;

        if old.order_status = 'RESERVED' and new.order_status not in ('CONFIRMED', 'CANCELLED', 'EXPIRED') then
            raise exception 'Invalid order_status transition from % to %', old.order_status, new.order_status;
        end if;

        if old.order_status = 'CONFIRMED' and new.order_status not in ('CHECKED_OUT', 'CANCELLED') then
            raise exception 'Invalid order_status transition from % to %', old.order_status, new.order_status;
        end if;

        if old.order_status = 'CHECKED_OUT' and new.order_status != 'RETURNED' then
            raise exception 'Invalid order_status transition from % to %', old.order_status, new.order_status;
        end if;

        if old.order_status = 'RETURNED' and new.order_status != 'CLOSED' then
            raise exception 'Invalid order_status transition from % to %', old.order_status, new.order_status;
        end if;

        if new.order_status = 'CONFIRMED' then
            select coalesce(sum(amount), 0) into p_paid from operations_history
            where order_id = new.id and operation_type in ('ADVANCE_PAYMENT', 'FINAL_PAYMENT');

            if p_paid < round(new.rental_cost * 0.30, 2) then
                select c.client_type, c.blocked_account, coalesce(bc.credit_limit, 0) into p_client_type, p_blocked, p_credit_limit from customers as c
                left join business_customers as bc on bc.customer_id = c.id where c.id = new.customer_id;

                if p_blocked or p_client_type <> 'BUSINESS' then
                    raise exception 'Required 30 percent advance payment missing and customer % is not eligible for B2B credit', new.customer_id;
                end if;

                select coalesce(sum(rental_cost), 0) into p_total_cost from rental_orders
                where customer_id = new.customer_id and order_status in ('RESERVED', 'CONFIRMED', 'CHECKED_OUT', 'RETURNED');

                select coalesce(sum(oh.amount), 0) into p_total_paid from operations_history as oh
                join rental_orders as ro on ro.id = oh.order_id where ro.customer_id = new.customer_id and ro.order_status in ('RESERVED', 'CONFIRMED', 'CHECKED_OUT', 'RETURNED')
                and oh.operation_type in ('ADVANCE_PAYMENT', 'FINAL_PAYMENT');

                if (p_total_cost - p_total_paid) > p_credit_limit then
                    raise exception 'B2B credit limit (%) exceeded (unpaid total: %)', p_credit_limit, (p_total_cost - p_total_paid);
                end if;
            end if;
        end if;

        return new;
    end;
$$;

create trigger rental_orders_status
before update on rental_orders
for each row
execute function rental_orders_trigger();



create or replace function operations_history_trigger()
returns trigger
language plpgsql
as $$
    begin
        raise exception 'Cannot update or delete % entry in operations_history. Add a CORRECTION entry instead.', old.operation_type;
    end;
$$;

create trigger operations_history_status
before update or delete on operations_history
for each row
execute function operations_history_trigger();


create or replace function kit_items_trigger()
returns trigger
language plpgsql
as $$
    begin
        if new.subkit_id is null then
            return new;
        end if;
        if new.subkit_id = new.kit_id then
            raise exception 'Kit % cannot contain itself.', new.kit_id;
        end if;
        if exists (
            with recursive check_cycle as (
                --starting point: get all items for the given kit_id
                select ki.kit_id, ki.subkit_id, 1 as depth
                from kit_items as ki
                where ki.kit_id = new.subkit_id and ki.subkit_id is not null and ki.id <> new.id
                union all
                --recursive part: for each subkit_id, get its items and check if it leads back to the original kit_id
                select ki.kit_id, ki.subkit_id, check_cycle.depth + 1
                from kit_items as ki
                join check_cycle on ki.kit_id = check_cycle.subkit_id
                where ki.subkit_id is not null and ki.id <> new.id and check_cycle.depth < 10
            )
            select 1 from check_cycle where subkit_id = new.kit_id
        ) then
            raise exception 'Cycle detected in kit_items: kit % cannot contain subkit %.', new.kit_id, new.subkit_id;
        end if;
        return new;
    end;
$$;

create trigger kit_items_status
before insert or update on kit_items
for each row
execute function kit_items_trigger();


create or replace function equipment_units_trigger()
returns trigger
language plpgsql
as $$
    begin
        if tg_op = 'INSERT' then
            insert into equipment_units_history (unit_id, status, valid_period) values (new.id, new.current_status, tstzrange(now(), null, '[)'));
        elsif tg_op = 'UPDATE' and old.current_status is distinct from new.current_status then
            update equipment_units_history set valid_period = tstzrange(lower(valid_period), now(), '[)')
            where unit_id = old.id and upper_inf(valid_period);
            insert into equipment_units_history (unit_id, status, valid_period) values (new.id, new.current_status, tstzrange(now(), null, '[)'));
        end if;
        return null;
    end;
$$;


create trigger equipment_units_status
after insert or update on equipment_units
for each row
execute function equipment_units_trigger();


create or replace function equipment_models_trigger()
returns trigger
language plpgsql
as $$
    begin
        if tg_op = 'INSERT' then
            insert into equipment_models_history (model_id, daily_rate, deposit, replacement_value, buffer_hours, valid_period)
            values (new.id, new.daily_rate, new.deposit, new.replacement_value, new.buffer_hours, tstzrange(now(), null, '[)'));
        elsif tg_op = 'UPDATE' and (old.daily_rate is distinct from new.daily_rate or old.deposit is distinct from new.deposit
            or old.replacement_value is distinct from new.replacement_value or old.buffer_hours is distinct from new.buffer_hours
        ) then update equipment_models_history set valid_period = tstzrange(lower(valid_period), now(), '[)') where model_id = old.id and upper_inf(valid_period);
            insert into equipment_models_history (model_id, daily_rate, deposit, replacement_value, buffer_hours, valid_period)
            values (new.id, new.daily_rate, new.deposit, new.replacement_value, new.buffer_hours, tstzrange(now(), null, '[)'));
        end if;
        return null;
    end;
$$;


create trigger equipment_models_status
after insert or update on equipment_models
for each row
execute function equipment_models_trigger();


create or replace function placeOrder(p_id int, p_start timestamp, p_end timestamp,  p_idempotency_key text,
                                      p_itemslist jsonb, p_technicians jsonb default '[]'::jsonb)
returns int
language plpgsql
as $$
    declare
        v_order_id int;
        v_blocked_account boolean;
        v_discount numeric;
        v_days int;
        v_total_cost numeric := 0;
        v_required_deposit numeric := 0;
        v_tech_hourly_wage numeric;
        v_tech_is_active boolean;

        current_unit record;
        current_technician record;
        current_item record;
        unavailable_units int;
    begin
        select id into v_order_id from rental_orders
        where idempotency_key = p_idempotency_key;
        if v_order_id is not null then
            return v_order_id;
        end if;

        select customers.blocked_account, customers.discount_rate into v_blocked_account, v_discount from customers where id = p_id;
        if not found or v_blocked_account then
            raise exception 'Customer % not found or account is blocked', p_id;
        end if;
        v_days := greatest(1, p_end::date - p_start::date);
        insert into rental_orders(customer_id, rental_start, rental_end, hold_expiry_date, idempotency_key, required_deposit, rental_cost)
        values (p_id, p_start, p_end,
                now() + interval '30 minutes', p_idempotency_key, 0, 0)
        returning id into v_order_id;

        for current_item in (
            select coalesce(gi.model_id, cart.model_id) as target_model_id, cart.kit_id, cart.quantity * coalesce(gi.total_quantity, 1) as required_quantity,
                   coalesce(kd.discount_rate, 0) as kit_discount, kd.is_active as kit_is_active
            from jsonb_to_recordset(coalesce(p_itemslist, '[]'::jsonb)) as cart(model_id int, kit_id int, quantity int)
            left join lateral getKitItems(cart.kit_id) as gi on true
            left join kit_definitions as kd on kd.id = cart.kit_id
            order by target_model_id
        ) loop
            if current_item.kit_id is not null and (current_item.kit_is_active is null or not current_item.kit_is_active) then
                raise exception 'Kit % not found or is inactive', current_item.kit_id;
            end if;
            if current_item.target_model_id is null or current_item.required_quantity is null or current_item.required_quantity <= 0 then
                raise exception 'Invalid item: model_id or kit_id and positive quantity must be provided';
            end if;
            unavailable_units := 0;
            for current_unit in (
                select eu.id as unit_id, em.daily_rate, em.buffer_hours, em.deposit
                from equipment_units as eu
                join equipment_models as em on em.id = eu.model_id
                where eu.model_id = current_item.target_model_id
                  and eu.current_status = 'AVAILABLE'
                  and not exists (
                      select 1 from rental_order_items as roi
                      where roi.unit_id = eu.id
                        and roi.allocation_status in ('RESERVED', 'CHECKED_OUT')
                        and roi.blocked_period && tsrange(p_start, p_end + make_interval(hours => em.buffer_hours), '[)')
                  )
                order by eu.id
                limit current_item.required_quantity
                for update of eu
            ) loop
                insert into rental_order_items(order_id, unit_id, kit_id, reservation_start, reservation_end, daily_wage, buffer_hours)
                values (v_order_id, current_unit.unit_id, current_item.kit_id, p_start, p_end,
                        current_unit.daily_rate, current_unit.buffer_hours);
                v_total_cost := v_total_cost + getTotalRentalCost(current_unit.daily_rate, v_days, greatest(coalesce(v_discount, 0), current_item.kit_discount));
                v_required_deposit := v_required_deposit + current_unit.deposit;
                unavailable_units := unavailable_units + 1;
            end loop;
            if unavailable_units < current_item.required_quantity then
                raise exception 'Not enough available units for model %: required %, available %',
                    current_item.target_model_id, current_item.required_quantity, unavailable_units;
            end if;
        end loop;

        if not exists (select 1 from rental_order_items where order_id = v_order_id) then
            raise exception 'Order must contain at least one equipment item';
        end if;

        for current_technician in (
            select technician_id, category_id
            from jsonb_to_recordset(coalesce(p_technicians, '[]'::jsonb)) as tech(technician_id int, category_id int)
            order by technician_id
        ) loop
            if current_technician.technician_id is null or current_technician.category_id is null then
                raise exception 'Invalid technician: technician_id and category_id must be provided';
            end if;

            select hourly_wage, is_active
            into v_tech_hourly_wage, v_tech_is_active
            from technicians
            where id = current_technician.technician_id
            for update;

            if not found or not v_tech_is_active then
                raise exception 'Technician % not found or is inactive', current_technician.technician_id;
            end if;

            if not exists (
                select 1 from technician_certifications
                where technician_id = current_technician.technician_id
                  and category_id = current_technician.category_id
                  and obtaining_certificate_date <= p_start::date
                  and (certificate_valid_date is null or certificate_valid_date >= p_end::date)
            ) then
                raise exception 'Technician % lacks valid certification for category %',
                    current_technician.technician_id, current_technician.category_id;
            end if;

            if exists (
                select 1 from order_technicians
                where technician_id = current_technician.technician_id
                  and booking_status in ('RESERVED', 'CONFIRMED')
                  and duty_period && tsrange(p_start, p_end, '[)')
            ) then
                raise exception 'Technician % is already booked in the requested period', current_technician.technician_id;
            end if;

            insert into order_technicians(order_id, technician_id, category_id, duty_period, hourly_wage)
            values (v_order_id, current_technician.technician_id, current_technician.category_id,
                    tsrange(p_start, p_end, '[)'), v_tech_hourly_wage);

            v_total_cost := v_total_cost + round(v_tech_hourly_wage * (extract(epoch from (p_end - p_start)) / 3600.0), 2);
        end loop;

        update rental_orders
        set rental_cost = v_total_cost, required_deposit = v_required_deposit
        where id = v_order_id;
        return v_order_id;
    end;
$$;

create or replace function payment_confirmation(p_order_id int, p_amount numeric, p_payment_method text, p_operation_type text, p_idempotency_key text)
returns int
language plpgsql
as $$
    declare
        v_payment_id int;
        v_order_status text;
        v_total_paid numeric;
        v_rental_cost numeric;
    begin
        select id into v_payment_id from operations_history
        where idempotency_key = p_idempotency_key;
        if v_payment_id is not null then
            return v_payment_id;
        end if;

        select order_status, rental_cost into v_order_status, v_rental_cost from rental_orders where id = p_order_id for update;
        if not found or v_order_status in ('CANCELLED', 'CLOSED', 'EXPIRED') then
            raise exception 'Rental order % not found or cannot accept payments (status: %)', p_order_id, v_order_status;
        end if;

        select id into v_payment_id from operations_history
        where idempotency_key = p_idempotency_key;
        if v_payment_id is not null then
            return v_payment_id;
        end if;

        insert into operations_history(order_id, idempotency_key, amount, payment_method, operation_type)
        values (p_order_id, p_idempotency_key, p_amount, p_payment_method, p_operation_type)
        returning id into v_payment_id;

        if v_order_status = 'RESERVED' then
            select coalesce(sum(amount), 0) into v_total_paid from operations_history
            where order_id = p_order_id and operation_type in ('ADVANCE_PAYMENT', 'FINAL_PAYMENT');
            if v_total_paid >= round(v_rental_cost * 0.30, 2) then
                update rental_orders set order_status = 'CONFIRMED'
                where id = p_order_id;
            end if;
        end if;
        return v_payment_id;
    end;
$$;



create or replace function reservation_return(p_order_id int, p_inspector_name text, p_inspections jsonb default '[]'::jsonb,
                                              p_return_date timestamp with time zone default current_timestamp)
returns numeric
language plpgsql
as $$
    declare
        damage_fine numeric := 0;
        return_fee numeric := 0;
        current_return_item record;
        status text;
    begin
        select order_status into status from rental_orders where id = p_order_id for update;
        if not found or status <> 'CHECKED_OUT' then
            raise exception 'Rental order % not found or cannot be returned (status: %)', p_order_id, status;
        end if;

        if exists (
            select 1 from jsonb_to_recordset(coalesce(p_inspections, '[]'::jsonb)) as return_note(unit_id int)
            where return_note.unit_id is null or not exists(
                select 1 from rental_order_items as roi
                where roi.order_id = p_order_id
                  and roi.allocation_status = 'CHECKED_OUT'
                  and roi.unit_id = return_note.unit_id
            )
        ) then
            raise exception 'Invalid inspection data provided for order %', p_order_id;
        end if;

        for current_return_item in (
            select roi.unit_id, roi.reservation_end, roi.daily_wage, em.replacement_value, coalesce(return_note.assessment, 'OK') as assessment,
                   coalesce(return_note.fine, 0) as fine, return_note.notes from rental_order_items as roi
            join equipment_units as eu on eu.id = roi.unit_id
            join equipment_models as em on em.id = eu.model_id
            left join jsonb_to_recordset(coalesce(p_inspections, '[]'::jsonb)) as return_note(unit_id int, assessment text, fine numeric, notes jsonb)
            on return_note.unit_id = roi.unit_id
            where roi.order_id = p_order_id and roi.allocation_status = 'CHECKED_OUT'
            order by eu.id
            for update of eu, roi
        ) loop
            insert into inspections(order_id, unit_id, inspection_type, inspection_date, inspector_name, assessment, fine, notes)
            values (p_order_id, current_return_item.unit_id, 'CHECK_IN', p_return_date, p_inspector_name,
                    current_return_item.assessment, current_return_item.fine, current_return_item.notes);

            damage_fine := damage_fine + least(current_return_item.fine, current_return_item.replacement_value);

            if current_return_item.assessment = 'DAMAGED' then
                update equipment_units set current_status = 'DAMAGED' where id = current_return_item.unit_id;
            else
                update equipment_units set current_status = 'AVAILABLE' where id = current_return_item.unit_id;
            end if;

            if p_return_date > current_return_item.reservation_end then
                return_fee := return_fee +
                least(round(greatest(1, p_return_date::date - current_return_item.reservation_end::date) * current_return_item.daily_wage, 2), current_return_item.replacement_value);
            end if;
            update rental_order_items set allocation_status = 'RETURNED' where order_id = p_order_id and unit_id = current_return_item.unit_id;
        end loop;

        if return_fee > 0 then
            insert into operations_history(order_id, idempotency_key, operation_date, amount, payment_method, operation_type)
            values (p_order_id, 'late-fee-' || p_order_id, p_return_date, return_fee, 'OTHER', 'LATE_FEE_CHARGE');
        end if;

        if damage_fine > 0 then
            insert into operations_history(order_id, idempotency_key, operation_date, amount, payment_method, operation_type)
            values (p_order_id, 'damage-' || p_order_id, p_return_date, damage_fine, 'OTHER', 'DAMAGE_DEDUCTION');
        end if;

        update order_technicians
        set booking_status = 'COMPLETED'
        where order_id = p_order_id and booking_status in ('RESERVED', 'CONFIRMED');

        update rental_orders
        set order_status = 'RETURNED', actual_start = coalesce(actual_start, p_return_date), actual_end = greatest(coalesce(actual_start, p_return_date), p_return_date)
        where id = p_order_id;

        return damage_fine + return_fee;
    end;
$$;

create or replace procedure cancel_expired_orders()
language plpgsql
as $$
    declare
        v_order record;
    begin
        for v_order in (
            select id from rental_orders
            where order_status = 'RESERVED'
              and hold_expiry_date is not null
              and hold_expiry_date < current_timestamp
            order by id
            for update skip locked
        ) loop
            update rental_orders set order_status = 'EXPIRED' where id = v_order.id;
            update rental_order_items set allocation_status = 'CANCELLED' where order_id = v_order.id and allocation_status = 'RESERVED';
            update order_technicians set booking_status = 'CANCELLED' where order_id = v_order.id and booking_status = 'RESERVED';
        end loop;
    end;
$$;
