create extension if not exists btree_gist;
create sequence if not exists test_sequence
minvalue 1000
increment 1;

create table if not exists equipment_categories(
    id   int generated always as identity primary key,
    name text not null,
    parent_id int references equipment_categories(id),
    check(parent_id is  null or parent_id <> id)
);

create table if not exists customers(
    id int generated always as identity primary key,
    client_type text not null
    check(client_type = 'BUSINESS' or client_type = 'INDIVIDUAL'),
    phone_number varchar unique not null,
    email_address text unique not null,
    discount_rate numeric(5, 2) not null default 0,
    check(discount_rate >= 0 and discount_rate <= 50),
    blocked_account boolean default false not null,
    register_date timestamptz default current_timestamp not null
);

create table if not exists individual_customers(
    clients_id int primary key references customers(id) on delete cascade,
    first_name text not null,
    middle_name text,
    last_name text not null,
    document_series text unique not null
);

create table if not exists business_customers(
    customer_id int primary key references customers(id) on delete cascade,
    company_name text not null,
    nip_number text unique not null,
    company_address text not null,
    credit_limit numeric(12, 2) not null,
    check(credit_limit >= 0),
    deferred_payment_days smallint default 0 not null,
    check(deferred_payment_days >= 0)
);

create table if not exists technicians(
    id int generated always as identity primary key,
    first_name text not null,
    middle_name text,
    last_name text not null,
    phone_number varchar unique,
    email_address text unique not null,
    hourly_wage numeric(10, 2) not null,
    check(hourly_wage > 0),
    is_active boolean not null default true
);


create table if not exists technician_certifications(
    technician_id int not null references technicians(id) on delete cascade,
    category_id int not null references equipment_categories(id),
    obtaining_certificate_date date not null,
    certificate_valid_date date,
    primary key (technician_id, category_id),
    check (certificate_valid_date is null or obtaining_certificate_date < certificate_valid_date)
);

create table if not exists equipment_models(
    id int generated always as identity primary key,
    model_name text unique not null,
    manufacturer text not null,
    category_id int not null references equipment_categories(id),
    daily_rate numeric(10, 2) not null,
    check(daily_rate > 0),
    deposit numeric(10, 2) not null,
    check(deposit >= 0),
    replacement_value numeric(10, 2) not null,
    check(replacement_value >= daily_rate),
    buffer_hours smallint not null,
    check(buffer_hours >= 0),
    technical_documentation jsonb
);

create table if not exists equipment_models_history(
    id int generated always as identity primary key,
    model_id int not null references equipment_models(id),
    daily_rate numeric(10, 2) not null,
    check(daily_rate > 0),
    deposit numeric(10, 2) not null,
    check(deposit >= 0),
    replacement_value numeric(10, 2) not null,
    check(replacement_value >= daily_rate),
    buffer_hours smallint not null,
    check(buffer_hours >= 0),
    valid_period tstzrange not null
);

create table if not exists pricing_rules(
    id int generated always as identity primary key,
    min_days int not null,
    max_days int not null,
    discount_rate numeric(5, 2) not null,
    check(min_days > 0 and max_days > 0 and min_days <= max_days and discount_rate >= 0 and discount_rate <= 50),
    is_active boolean not null default true
);

create table if not exists equipment_units(
    id int generated always as identity primary key,
    model_id int not null references equipment_models(id),
    serial_number text unique not null,
    inventory_code text unique not null,
    location text not null,
    purchase_date date not null,
    current_status text not null,
    check(current_status = 'AVAILABLE' or current_status = 'DAMAGED' or current_status = 'MAINTENANCE' or current_status = 'RETIRED')
);

create table if not exists equipment_units_history(
    id int generated always as identity primary key,
    unit_id int not null references equipment_units(id),
    status text not null,
    check(status = 'AVAILABLE' or status = 'DAMAGED' or status = 'MAINTENANCE' or status = 'RETIRED'),
    valid_period tstzrange not null
);

create table if not exists kit_definitions(
    id int generated always as identity primary key,
    kit_name text unique not null,
    is_active boolean not null default true,
    discount_rate numeric(5, 2) not null default 0,
    check(discount_rate >= 0 and discount_rate <= 50)
);

create table if not exists kit_items(
    id int generated always as identity primary key,
    kit_id int not null references kit_definitions(id),
    model_id int references equipment_models(id),
    subkit_id int references kit_definitions(id),
    quantity int not null,
    check(quantity > 0),
    check((model_id is not null and subkit_id is null) or (model_id is null and subkit_id is not null and subkit_id <> kit_id))
);


create table if not exists rental_orders(
    id int primary key default nextval('test_sequence'),
    uuid uuid not null unique default gen_random_uuid(),
    idempotency_key text not null unique,
    customer_id int not null references customers(id),
    pricing_id int references pricing_rules(id),
    order_status text not null default 'RESERVED',
    check(order_status = 'RESERVED' or order_status = 'CONFIRMED' or order_status = 'CHECKED_OUT' or order_status = 'RETURNED' or order_status = 'CLOSED' or order_status = 'CANCELLED' or order_status = 'EXPIRED'),
    rental_start timestamp not null,
    rental_end timestamp not null,
    check (rental_start < rental_end),
    hold_expiry_date timestamptz,
    actual_start timestamptz,
    actual_end timestamptz,
    check (actual_end is null or (actual_start is not null and actual_start <= actual_end)),
    required_deposit numeric(12, 2) not null,
    check (required_deposit >= 0),
    rental_cost numeric(12, 2) not null,
    check(rental_cost >= 0)
);


create table if not exists rental_order_items(
    id int generated always as identity primary key,
    order_id int not null references rental_orders(id),
    unit_id int not null references equipment_units(id),
    kit_id int references kit_definitions(id),
    unique(order_id, unit_id),
    reservation_start timestamp not null,
    reservation_end timestamp not null,
    check (reservation_start < reservation_end),
    daily_wage numeric(10, 2) not null,
    check(daily_wage > 0),
    buffer_hours smallint not null,
    check(buffer_hours >= 0),
    allocation_status text not null default 'RESERVED',
    check(allocation_status = 'RESERVED' or allocation_status = 'CHECKED_OUT' or allocation_status = 'RETURNED' or allocation_status = 'CANCELLED'),
    blocked_period tsrange generated always as (
        tsrange(reservation_start, reservation_end + make_interval(hours => buffer_hours), '[)')
    ) stored,
    exclude using gist (
        unit_id with =,
        blocked_period with &&
    ) where (allocation_status in ('RESERVED', 'CHECKED_OUT'))
);

create table if not exists order_technicians(
    id int generated always as identity primary key,
    order_id int not null references rental_orders(id),
    technician_id int not null references technicians(id),
    category_id int not null references equipment_categories(id),
    duty_period tsrange not null,
    check(not isempty(duty_period) and not lower_inf(duty_period) and not upper_inf(duty_period)),
    hourly_wage numeric(10, 2) not null,
    check(hourly_wage > 0),
    booking_status text not null default 'RESERVED',
    check(booking_status = 'RESERVED' or booking_status = 'CONFIRMED' or booking_status = 'COMPLETED' or booking_status = 'CANCELLED'),
    exclude using gist (
        technician_id with =,
        duty_period with &&
    ) where (booking_status in ('RESERVED', 'CONFIRMED'))
);

create table if not exists inspections(
    id int generated always as identity,
    order_id int not null references rental_orders(id),
    unit_id int not null references equipment_units(id),
    inspection_type text not null,
    check(inspection_type = 'CHECK_OUT' or inspection_type = 'CHECK_IN' or inspection_type = 'MAINTENANCE'),
    inspection_date timestamptz not null default current_timestamp,
    inspector_name text not null,
    assessment text not null,
    check(assessment = 'OK' or assessment = 'MINOR_WEAR' or assessment = 'DAMAGED'),
    fine numeric(10, 2) not null default 0,
    check(fine >= 0),
    notes jsonb,
    primary key(id, inspection_date)
)partition by range (inspection_date);

create table if not exists inspections_2024 partition of inspections
    for values from ('2024-01-01 00:00:00+00') to ('2025-01-01 00:00:00+00');

create table if not exists inspections_2025 partition of inspections
    for values from ('2025-01-01 00:00:00+00') to ('2026-01-01 00:00:00+00');

create table if not exists inspections_2026 partition of inspections
    for values from ('2026-01-01 00:00:00+00') to ('2027-01-01 00:00:00+00');

create table if not exists default_option partition of inspections
    default;


create table if not exists operations_history(
    id int generated always as identity,
    order_id int not null references rental_orders(id),
    idempotency_key text not null,
    operation_date timestamptz not null default current_timestamp,
    amount numeric(12, 2) not null,
    check(amount > 0),
    payment_method text not null,
    check(payment_method = 'CASH' or payment_method = 'CARD' or payment_method = 'BANK_TRANSFER'
              or payment_method = 'PAYPAL' or payment_method = 'OTHER'),
    operation_type text not null,
    check(operation_type = 'ADVANCE_PAYMENT' or operation_type = 'FINAL_PAYMENT'
              or operation_type = 'DEPOSIT_LOCK'
              or operation_type = 'DEPOSIT_REFUND' or operation_type = 'LATE_FEE_CHARGE'
              or operation_type = 'DAMAGE_DEDUCTION'
              or operation_type = 'CORRECTION'),
    payment_amount numeric(12, 2) generated always as (
        case
            when operation_type = 'DEPOSIT_REFUND' then -amount
            else amount
        end
    ) stored,
    primary key(id, operation_date),
    unique (idempotency_key, operation_date)
)partition by range(operation_date);

create table if not exists operations_history_2024 partition of operations_history
    for values from ('2024-01-01 00:00:00+00') to ('2025-01-01 00:00:00+00');

create table if not exists operations_history_2025 partition of operations_history
    for values from ('2025-01-01 00:00:00+00') to ('2026-01-01 00:00:00+00');

create table if not exists operations_history_2026 partition of operations_history
    for values from('2026-01-01 00:00:00+00') to ('2027-01-01 00:00:00+00');

create table if not exists default_operations partition of operations_history
    default;


create or replace function getKitItems(p_kit_id int)
returns table(model_id int, total_quantity int)
language sql
stable
as $$
    with recursive itemCount as(
        --starting point: get all items for the given kit_id
        select model_id, subkit_id, quantity, 1 as depth from kit_items as kits
        where kit_id = p_kit_id
        union all
        --recursive part: for each subkit_id, get its items and multiply the quantity by the parent quantity
        select kits.model_id, kits.subkit_id, kits.quantity * itemCount.quantity, itemCount.depth + 1
        from kit_items as kits
        inner join itemCount on kits.kit_id = itemCount.subkit_id
        where itemCount.subkit_id is not null and itemCount.depth < 10
    )
    select itemCount.model_id, sum(itemCount.quantity)::int as total_quantity from itemCount
    where itemCount.model_id is not null
    group by itemCount.model_id;
$$;

create or replace function getAvailableUnits(p_start timestamp, p_end timestamp)
returns table (unit_id int, model_id int, model_name text, serial_number text, inventory_code text, location text, daily_rate numeric)
language sql
stable
as $$
    select eu.id, em.id, model_name, serial_number, inventory_code, location, daily_rate from equipment_units as eu
    join equipment_models as em on eu.model_id = em.id
    where current_status = 'AVAILABLE'
    and not exists(
        select 1 from rental_order_items as roi
        where roi.unit_id = eu.id
        and roi.allocation_status in ('RESERVED', 'CHECKED_OUT')
        and roi.blocked_period && tsrange(p_start, p_end + make_interval(hours => em.buffer_hours), '[)')
    );
$$;

create or replace function getTotalRentalCost(p_daily_rate numeric, p_days int, p_discount_rate numeric)
returns numeric
language sql
stable
as $$
    select round(p_daily_rate * p_days * (1 - greatest(max(discount_rate), p_discount_rate) / 100.0), 2) from pricing_rules
    where is_active = true
    and p_days between min_days and max_days;
    $$;

create or replace view rentalAndReturnOrders as
    select ro.id as order_id, ro.order_status, roi.allocation_status, roi.reservation_start, roi.reservation_end, em.model_name, eu.serial_number,
    eu.inventory_code, eu.location, ro.customer_id, c.phone_number, c.email_address,
        case
            when roi.allocation_status = 'RESERVED' then 'CHECK_OUT'
            else 'CHECK_IN'
        end as warehouse_action,

        case
            when c.client_type = 'INDIVIDUAL' then ic.first_name || ' ' || ic.last_name
            else bc.company_name
        end as customer_name
    from rental_orders as ro
    join rental_order_items as roi on ro.id = roi.order_id
    join equipment_units as eu on roi.unit_id = eu.id
    join equipment_models as em on eu.model_id = em.id
    join customers as c on ro.customer_id = c.id
    left join individual_customers as ic on c.id = ic.clients_id
    left join business_customers as bc on c.id = bc.customer_id
    where (ro.order_status in ('RESERVED', 'CONFIRMED') and roi.allocation_status = 'RESERVED' and roi.reservation_start::date = current_date)
    or (ro.order_status = 'CHECKED_OUT'and roi.allocation_status = 'CHECKED_OUT' and roi.reservation_end::date = current_date);




create or replace view afterDeadlineRate as
    select roi.order_id, c.id as customer_id, c.client_type,
        case
        when c.client_type = 'INDIVIDUAL' then ic.first_name || ' ' || ic.last_name
        else bc.company_name
    end as customer_name,
    c.phone_number, c.email_address, em.model_name, eu.serial_number, eu.inventory_code,
    roi.reservation_end as planned_return,
    greatest(1, current_date - roi.reservation_end::date) as overdue_days,
    roi.daily_wage, em.replacement_value,
    least(round(greatest(1, current_date - roi.reservation_end::date) * roi.daily_wage, 2), em.replacement_value) as current_late_fee
    from rental_order_items as roi
    join rental_orders as ro on ro.id = roi.order_id
    join customers as c on ro.customer_id = c.id
    join equipment_units as eu on roi.unit_id = eu.id
    join equipment_models as em on eu.model_id = em.id
    left join individual_customers as ic on c.id = ic.clients_id
    left join business_customers as bc on c.id = bc.customer_id
    where ro.order_status = 'CHECKED_OUT' and roi.allocation_status = 'CHECKED_OUT' and roi.reservation_end < current_timestamp;


create or replace view reservedButDestroyed as
    select roi.order_id, ro.order_status, roi.reservation_start as planned_pickup, c.id as customer_id, c.client_type,
        case
        when c.client_type = 'INDIVIDUAL' then ic.first_name || ' ' || ic.last_name
        else bc.company_name
    end as customer_name,
    c.phone_number, c.email_address, em.model_name, eu.serial_number, eu.inventory_code, eu.current_status
    from rental_order_items as roi
    join rental_orders as ro on ro.id = roi.order_id
    join customers as c on ro.customer_id = c.id
    join equipment_units as eu on roi.unit_id = eu.id
    join equipment_models as em on eu.model_id = em.id
    left join individual_customers as ic on c.id = ic.clients_id
    left join business_customers as bc on c.id = bc.customer_id
    where ro.order_status in ('RESERVED', 'CONFIRMED') and roi.allocation_status = 'RESERVED'
    and roi.reservation_start >= current_timestamp and eu.current_status <> 'AVAILABLE';



create or replace view revenueReport as
    select date_trunc('year', oh.operation_date)::date as year, date_trunc('quarter', oh.operation_date)::date as quarter, date_trunc('month', oh.operation_date)::date as month, c.client_type,
        coalesce(sum(oh.amount) filter (where oh.operation_type in ('ADVANCE_PAYMENT', 'FINAL_PAYMENT')), 0) as rental_revenue,
        coalesce(sum(oh.amount) filter (where oh.operation_type = 'LATE_FEE_CHARGE'), 0) as late_fees,
        coalesce(sum(oh.amount) filter (where oh.operation_type = 'DAMAGE_DEDUCTION'), 0) as damage_deductions,
        coalesce(sum(oh.payment_amount) filter (where oh.operation_type in ('DEPOSIT_LOCK', 'DEPOSIT_REFUND')), 0) as deposit_balance
    from operations_history as oh
    join rental_orders as ro on ro.id = oh.order_id
    join customers as c on c.id = ro.customer_id
    group by rollup (date_trunc('year', oh.operation_date)::date, date_trunc('quarter', oh.operation_date)::date, date_trunc('month', oh.operation_date)::date, c.client_type);


create or replace view modelRoiReport as
with rental_stats as (
    select eu.model_id, sum(greatest(1, roi.reservation_end::date - roi.reservation_start::date))::int as total_rental_days, round(sum(greatest(1, roi.reservation_end::date - roi.reservation_start::date) * roi.daily_wage), 2) as total_revenue
    from rental_order_items as roi
    join equipment_units as eu on eu.id = roi.unit_id
    where roi.allocation_status <> 'CANCELLED'
    group by eu.model_id
),
damage_stats as (
    select eu.model_id, coalesce(sum(i.fine), 0) as total_damage_fines
    from inspections as i
    join equipment_units as eu on eu.id = i.unit_id
    where i.assessment = 'DAMAGED'
    group by eu.model_id
)
select equipment_models.id, equipment_models.model_name, equipment_models.manufacturer, equipment_categories.name as category_name,
    equipment_models.daily_rate, equipment_models.replacement_value,
    coalesce(rental_stats.total_revenue, 0) as total_revenue,
    coalesce(damage_stats.total_damage_fines, 0) as total_damage_fines,
    coalesce(rental_stats.total_rental_days, 0) as total_rental_days,
    coalesce(round(coalesce(rental_stats.total_revenue, 0) * 100.0 / nullif(sum(coalesce(rental_stats.total_revenue, 0)) over w, 0), 2), 0) as category_revenue_share_pct,
    rank() over (w order by coalesce(rental_stats.total_revenue, 0) desc) as category_rank
from equipment_models
join equipment_categories on equipment_models.category_id = equipment_categories.id
left join rental_stats on equipment_models.id = rental_stats.model_id
left join damage_stats on equipment_models.id = damage_stats.model_id
window w as (partition by equipment_models.category_id)
order by equipment_models.id;

create or replace function generateCalendar(start_date date, end_date date)
returns table(date date, occupied_units int)
language sql
stable as
$$
    select d::date, count(distinct roi.unit_id)::int as occupied_units
    from generate_series(start_date::timestamp, end_date::timestamp, interval '1 day') as d
    left join rental_order_items roi on roi.allocation_status <> 'CANCELLED' and roi.blocked_period && tsrange(d, d + interval '1 day', '[)')
    group by d::date
    order by d::date;
$$;


create or replace view borrowers as
    with sumClient as (
    select customer_id, count(*) as order_amount, sum(rental_cost) as order_revenue from rental_orders
    where order_status not in ('CANCELLED', 'EXPIRED')
    group by customer_id
),
    rentalHistory as (
        select ro.customer_id,
            coalesce(sum(oh.amount) filter (where oh.operation_type in ('ADVANCE_PAYMENT', 'FINAL_PAYMENT')), 0) as total_paid,
            coalesce(sum(oh.amount) filter (where oh.operation_type in ('LATE_FEE_CHARGE', 'DAMAGE_DEDUCTION')), 0) as total_penalties
        from operations_history as oh
        join rental_orders as ro on ro.id = oh.order_id
        where ro.order_status not in ('CANCELLED', 'EXPIRED')
        group by ro.customer_id
)
    select customers.id, customers.client_type,
        case
            when customers.client_type = 'INDIVIDUAL' then ic.first_name || ' ' || ic.last_name
            else bc.company_name
        end as customer_name,
        customers.phone_number, customers.email_address, sumClient.order_amount, sumClient.order_revenue,
        coalesce(rentalHistory.total_paid, 0) as total_paid,
        coalesce(rentalHistory.total_penalties, 0) as total_penalties,
        (sumClient.order_revenue + coalesce(rentalHistory.total_penalties, 0) - coalesce(rentalHistory.total_paid, 0)) as debt,
        jsonb_build_object(
            'orders_count', sumClient.order_amount,
            'rental_cost', sumClient.order_revenue,
            'penalties', coalesce(rentalHistory.total_penalties, 0),
            'paid', coalesce(rentalHistory.total_paid, 0),
            'debt', sumClient.order_revenue + coalesce(rentalHistory.total_penalties, 0) - coalesce(rentalHistory.total_paid, 0)
        ) as debt_summary
    from customers
    left join individual_customers as ic on ic.clients_id = customers.id
    left join business_customers as bc on bc.customer_id = customers.id
    join sumClient on sumClient.customer_id = customers.id
    left join rentalHistory on rentalHistory.customer_id = customers.id
    where (sumClient.order_revenue + coalesce(rentalHistory.total_penalties, 0) - coalesce(rentalHistory.total_paid, 0)) > 0;


create or replace function archivedInspections(p_unit_id int, p_date timestamptz)
returns table(unit_id int, model_name text, serial_number text, daily_rate numeric, deposit numeric, buffer_hours smallint, status text)
language sql
stable as $$
    select eu.id, em.model_name, eu.serial_number, emh.daily_rate, emh.deposit, emh.buffer_hours, euh.status
    from equipment_units as eu
    join equipment_models as em on em.id = eu.model_id
    left join equipment_units_history as euh on eu.id = euh.unit_id and euh.valid_period @> p_date
    left join equipment_models_history as emh on eu.model_id = emh.model_id and emh.valid_period @> p_date
    where eu.id = p_unit_id;
$$;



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




--sample data
insert into equipment_categories (name, parent_id) values
    ('Kamery', null),
    ('Audio', null);

insert into equipment_categories (name, parent_id) values
    ('Kamery filmowe', 1),
    ('Oświetlenie',    null);

insert into customers (client_type, phone_number, email_address, discount_rate, blocked_account) values
    ('INDIVIDUAL', '100200300', 'jan.kowalski@gmail.com', 10.00, false),
    ('BUSINESS',   '400500600', 'studiofilm@gmail.com',   15.00, false),
    ('INDIVIDUAL', '500600700', 'anna.nowicka@gmail.com',  0.00, false),
    ('INDIVIDUAL', '600700800', 'tomasz.kowalczyk@gmail.com', 0.00, true);

insert into individual_customers (clients_id, first_name, last_name, document_series) values
    (1, 'Jan',    'Kowalski',  'ABC123456'),
    (3, 'Anna',   'Nowicka',   'DEF654321'),
    (4, 'Tomasz', 'Kowalczyk', 'GHI987654');

insert into business_customers (customer_id, company_name, nip_number, company_address, credit_limit, deferred_payment_days) values
    (2, 'Studio Film Sp. z o.o.', '1234567890', 'ul. Filmowa 10, Warszawa', 25000.00, 14);

insert into technicians (first_name, last_name, phone_number, email_address, hourly_wage, is_active) values
    ('Anna',  'Nowak',      null,        'anna.nowak@gmail.com',       120.50, true),
    ('Piotr', 'Zieliński',  '700800900', 'piotr.zielinski@gmail.com',   95.00, true),
    ('Karol', 'Wiśniewski', '800900100', 'karol.wisniewski@gmail.com', 110.00, false);

insert into technician_certifications (technician_id, category_id, obtaining_certificate_date, certificate_valid_date) values
    (1, 1, '2025-01-10', '2027-01-10'),
    (2, 2, '2025-02-15', null),
    (2, 3, '2024-01-10', '2025-01-10'),
    (3, 4, '2025-03-01', null);

insert into equipment_models (model_name, manufacturer, category_id, daily_rate, deposit, replacement_value, buffer_hours, technical_documentation) values
    ('Kamera Sony FX6',  'Sony',     3, 650.00, 3000.00, 28000.00, 24, '{"sensor": "Full-Frame", "mount": "E-mount"}'::jsonb),
    ('Mikrofon Rode NT1','Rode',     2,  60.00,  200.00,  1100.00, 12, '{"type": "condenser", "connector": "XLR"}'::jsonb),
    ('Statyw Sachtler',  'Sachtler', 1, 120.00,    0.00,  4500.00,  0, null),
    ('Kamera Canon C70', 'Canon',    3, 500.00, 2500.00, 22000.00, 24, '{"sensor": "Super 35", "mount": "RF"}'::jsonb),
    ('Lampa Aputure 600d','Aputure', 4, 250.00,  800.00,  8500.00, 12, '{"power": "600W", "mount": "Bowens"}'::jsonb);

insert into equipment_models_history (model_id, daily_rate, deposit, replacement_value, buffer_hours, valid_period) values
    (1, 600.00, 2500.00, 28000.00, 24, '[2025-01-01 00:00:00+00, 2025-06-01 00:00:00+00)'::tstzrange);

update equipment_models_history
set valid_period = '[2025-06-01 00:00:00+00,)'::tstzrange
where model_id = 1 and upper_inf(valid_period);

update equipment_models_history
set valid_period = '[2025-01-15 00:00:00+00,)'::tstzrange
where model_id = 2 and upper_inf(valid_period);

insert into pricing_rules (min_days, max_days, discount_rate, is_active) values
    (1,    3,  0.00, true),
    (4,    6, 10.00, true),
    (7, 9999, 20.00, true),
    (2,    2, 15.00, false);

insert into equipment_units (model_id, serial_number, inventory_code, location, purchase_date, current_status) values
    (1, 'SN123456', 'INV-CAM-001', 'Regał A1', '2025-03-01', 'AVAILABLE'),
    (2, 'SN654321', 'INV-AUD-001', 'Regał B2', '2025-04-15', 'AVAILABLE'),
    (2, 'SN654322', 'INV-AUD-002', 'Serwis',   '2025-04-15', 'MAINTENANCE'),
    (3, 'SN777001', 'INV-STA-001', 'Magazyn',  '2024-01-10', 'DAMAGED'),
    (3, 'SN777002', 'INV-STA-002', 'Archiwum', '2022-05-20', 'RETIRED'),
    (4, 'SN888001', 'INV-CAM-002', 'Regał A2', '2025-05-10', 'AVAILABLE'),
    (5, 'SN999001', 'INV-LAM-001', 'Regał C1', '2025-06-01', 'AVAILABLE'),
    (2, 'SN654323', 'INV-AUD-003', 'Regał B3', '2025-06-15', 'AVAILABLE'),
    (2, 'SN654324', 'INV-AUD-004', 'Regał B3', '2025-06-15', 'AVAILABLE');

insert into equipment_units_history (unit_id, status, valid_period) values
    (3, 'AVAILABLE', '[2025-04-15 00:00:00+00, 2025-08-01 10:00:00+00)'::tstzrange),
    (4, 'AVAILABLE', '[2024-01-10 00:00:00+00, 2025-09-12 16:30:00+00)'::tstzrange);

update equipment_units_history
set valid_period = '[2025-03-01 00:00:00+00,)'::tstzrange
where unit_id = 1 and upper_inf(valid_period);

update equipment_units_history
set valid_period = '[2025-08-01 10:00:00+00,)'::tstzrange
where unit_id = 3 and upper_inf(valid_period);

update equipment_units_history
set valid_period = '[2025-09-12 16:30:00+00,)'::tstzrange
where unit_id = 4 and upper_inf(valid_period);

insert into kit_definitions (kit_name, is_active, discount_rate) values
    ('Zestaw filmowy',          true,  15.00),
    ('Zestaw Dokumentalny Pro', true,  20.00),
    ('Zestaw Archiwalny',       false,  0.00),
    ('Zestaw Podwójny',         true,  25.00);

insert into kit_items (kit_id, model_id, subkit_id, quantity) values
    (1, 1,    null, 1),
    (1, 2,    null, 2),
    (2, null, 1,    1),
    (2, 3,    null, 1),
    (4, null, 1,    2),
    (4, 2,    null, 1);

insert into rental_orders (idempotency_key, customer_id, pricing_id, order_status, rental_start, rental_end, hold_expiry_date, actual_start, actual_end, required_deposit, rental_cost) values
    ('req-sample-1000', 2, 2,    'RETURNED',    '2026-05-01 08:00:00', '2026-05-05 08:00:00', null, '2026-05-01 08:10:00+02', '2026-05-05 07:50:00+02', 3200.00, 2772.00),
    ('req-sample-1001', 2, null, 'RESERVED',    '2026-06-10 10:00:00', '2026-06-12 10:00:00', '2026-06-09 10:00:00+02', null, null, 3000.00, 1300.00),
    ('req-sample-1002', 1, 1,    'CONFIRMED',   localtimestamp, localtimestamp + interval '2 days', null, null, null, 200.00, 108.00),
    ('req-sample-1003', 1, 1,    'CHECKED_OUT', localtimestamp - interval '5 days', localtimestamp - interval '2 days', null, current_timestamp - interval '5 days', null, 3000.00, 1950.00),
    ('req-sample-1004', 2, 1,    'RESERVED',    localtimestamp + interval '5 days', localtimestamp + interval '7 days', current_timestamp + interval '1 day', null, null, 0.00, 240.00),
    ('req-sample-1005', 1, 1,    'RETURNED',    '2026-07-10 09:00:00', '2026-07-12 09:00:00', null, '2026-07-10 09:05:00+02', '2026-07-12 08:50:00+02', 2500.00, 1000.00),
    ('req-sample-1006', 3, 1,    'CLOSED',      '2026-08-01 09:00:00', '2026-08-01 17:00:00', null, '2026-08-01 09:00:00+02', '2026-08-01 17:00:00+02', 200.00,   60.00),
    ('req-sample-1007', 3, 1,    'CANCELLED',   '2026-08-05 10:00:00', '2026-08-07 10:00:00', null, null, null, 3000.00, 1300.00),
    ('req-sample-1008', 3, 1,    'EXPIRED',     '2026-08-10 10:00:00', '2026-08-12 10:00:00', '2026-08-09 10:00:00+02', null, null, 200.00, 120.00);

insert into rental_order_items (order_id, unit_id, kit_id, reservation_start, reservation_end, daily_wage, buffer_hours, allocation_status) values
    (1000, 1, 1,    '2026-05-01 08:00:00', '2026-05-05 08:00:00', 650.00, 24, 'RETURNED'),
    (1000, 2, 1,    '2026-05-01 08:00:00', '2026-05-05 08:00:00',  60.00, 12, 'RETURNED'),
    (1001, 1, null, '2026-06-10 10:00:00', '2026-06-12 10:00:00', 650.00, 24, 'RESERVED'),
    (1002, 2, null, localtimestamp, localtimestamp + interval '2 days', 60.00, 12, 'RESERVED'),
    (1003, 1, null, localtimestamp - interval '5 days', localtimestamp - interval '2 days', 650.00, 24, 'CHECKED_OUT'),
    (1004, 4, null, localtimestamp + interval '5 days', localtimestamp + interval '7 days', 120.00, 0, 'RESERVED'),
    (1005, 6, null, '2026-07-10 09:00:00', '2026-07-12 09:00:00', 500.00, 24, 'RETURNED'),
    (1006, 2, null, '2026-08-01 09:00:00', '2026-08-01 17:00:00',  60.00, 12, 'RETURNED'),
    (1007, 1, null, '2026-08-05 10:00:00', '2026-08-07 10:00:00', 650.00, 24, 'CANCELLED'),
    (1008, 2, null, '2026-08-10 10:00:00', '2026-08-12 10:00:00',  60.00, 12, 'CANCELLED');

insert into order_technicians (order_id, technician_id, category_id, duty_period, hourly_wage, booking_status) values
    (1000, 1, 1, '[2026-05-01 08:00:00, 2026-05-05 16:00:00)'::tsrange, 120.50, 'COMPLETED'),
    (1001, 1, 1, '[2026-06-10 09:00:00, 2026-06-12 18:00:00)'::tsrange, 120.50, 'RESERVED');

insert into inspections (order_id, unit_id, inspection_type, inspection_date, inspector_name, assessment, fine, notes) values
    (1000, 4, 'MAINTENANCE', '2024-06-15 11:00:00+00', 'Marek Magazynier', 'OK',         0.00,   '{"note": "Przegląd okresowy 2024"}'::jsonb),
    (1000, 1, 'CHECK_OUT',   '2025-05-01 08:05:00+00', 'Marek Magazynier', 'OK',         0.00,   '{"accessories": ["bateria x3", "ładowarka"]}'::jsonb),
    (1000, 1, 'CHECK_IN',    '2026-05-05 07:55:00+00', 'Marek Magazynier', 'MINOR_WEAR', 0.00,   '{"comment": "Lekkie ślady na stopce"}'::jsonb),
    (1000, 2, 'CHECK_IN',    '2026-05-05 08:00:00+00', 'Anna Serwisant',   'DAMAGED',    150.00, '{"damage": "Wgnieciona siatka mikrofonu"}'::jsonb);

insert into operations_history (order_id, idempotency_key, operation_date, amount, payment_method, operation_type) values
    (1000, 'pay-2024-001', '2024-11-10 12:00:00+00',  500.00, 'CARD',          'ADVANCE_PAYMENT'),
    (1000, 'pay-2025-001', '2025-05-01 08:00:00+00', 2272.00, 'BANK_TRANSFER', 'FINAL_PAYMENT'),
    (1000, 'pay-2026-001', '2026-05-01 08:02:00+00', 3200.00, 'CARD',          'DEPOSIT_LOCK'),
    (1000, 'pay-2026-002', '2026-05-05 08:05:00+00',  150.00, 'OTHER',         'DAMAGE_DEDUCTION'),
    (1000, 'pay-2026-003', '2026-05-05 08:10:00+00', 3050.00, 'CARD',          'DEPOSIT_REFUND'),
    (1000, 'pay-2026-004', '2026-05-05 08:12:00+00',  100.00, 'CASH',          'LATE_FEE_CHARGE'),
    (1001, 'pay-2026-005', '2026-06-08 15:00:00+00',  390.00, 'PAYPAL',        'ADVANCE_PAYMENT'),
    (1005, 'pay-2026-006', '2026-07-10 09:00:00+00', 1000.00, 'CARD',          'FINAL_PAYMENT'),
    (1002, 'pay-2026-007', '2026-12-08 10:00:00+00',   35.00, 'CASH',          'ADVANCE_PAYMENT'),
    (1006, 'pay-2026-008', '2026-08-01 09:00:00+00',   60.00, 'CARD',          'FINAL_PAYMENT');



