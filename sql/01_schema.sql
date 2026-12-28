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
    register_date timestamptz default current_timestamp not null,
    unique (id, client_type)
);

create table if not exists individual_customers(
    clients_id int primary key,
    client_type text not null default 'INDIVIDUAL'
    check(client_type = 'INDIVIDUAL'),
    first_name text not null,
    middle_name text,
    last_name text not null,
    document_series text unique not null,
    foreign key (clients_id, client_type) references customers(id, client_type) on delete cascade
);

create table if not exists business_customers(
    customer_id int primary key,
    client_type text not null default 'BUSINESS'
    check(client_type = 'BUSINESS'),
    company_name text not null,
    nip_number text unique not null,
    company_address text not null,
    credit_limit numeric(12, 2) not null,
    check(credit_limit >= 0),
    deferred_payment_days smallint default 0 not null,
    check(deferred_payment_days >= 0),
    foreign key (customer_id, client_type) references customers(id, client_type) on delete cascade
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
    is_active boolean not null default true,
    exclude using gist (
        int4range(min_days, max_days, '[]') with &&
    ) where (is_active)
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
    order_id int references rental_orders(id),
    unit_id int not null references equipment_units(id),
    inspection_type text not null,
    check(inspection_type = 'CHECK_OUT' or inspection_type = 'CHECK_IN' or inspection_type = 'MAINTENANCE'),
    check(inspection_type = 'MAINTENANCE' or order_id is not null),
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

create table if not exists inspections_2027 partition of inspections
    for values from ('2027-01-01 00:00:00+00') to ('2028-01-01 00:00:00+00');

create table if not exists inspections_2028 partition of inspections
    for values from ('2028-01-01 00:00:00+00') to ('2029-01-01 00:00:00+00');

create table if not exists default_option partition of inspections
    default;


create table if not exists operations_history(
    id int generated always as identity,
    order_id int not null references rental_orders(id),
    idempotency_key text not null,
    operation_date timestamptz not null default current_timestamp,
    amount numeric(12, 2) not null,
    payment_method text not null,
    check(payment_method = 'CASH' or payment_method = 'CARD' or payment_method = 'BANK_TRANSFER'
              or payment_method = 'PAYPAL' or payment_method = 'OTHER'),
    operation_type text not null,
    check(operation_type = 'ADVANCE_PAYMENT' or operation_type = 'FINAL_PAYMENT'
              or operation_type = 'DEPOSIT_LOCK'
              or operation_type = 'DEPOSIT_REFUND' or operation_type = 'LATE_FEE_CHARGE'
              or operation_type = 'DAMAGE_DEDUCTION'
              or operation_type = 'CORRECTION'),
    check((operation_type = 'CORRECTION' and amount <> 0) or (operation_type <> 'CORRECTION' and amount > 0)),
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

create table if not exists operations_history_2027 partition of operations_history
    for values from('2027-01-01 00:00:00+00') to ('2028-01-01 00:00:00+00');

create table if not exists operations_history_2028 partition of operations_history
    for values from('2028-01-01 00:00:00+00') to ('2029-01-01 00:00:00+00');

create table if not exists default_operations partition of operations_history
    default;

create table if not exists payment_idempotency_keys(
    idempotency_key text primary key,
    order_id int not null references rental_orders(id),
    payment_id int
);
