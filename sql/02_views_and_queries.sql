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
    select round(p_daily_rate * p_days * (1 - greatest(coalesce(max(discount_rate), 0), coalesce(p_discount_rate, 0)) / 100.0), 2) from pricing_rules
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
    where (ro.order_status = 'CONFIRMED' and roi.allocation_status = 'RESERVED' and roi.reservation_start::date = current_date)
    or (ro.order_status = 'CHECKED_OUT' and roi.allocation_status = 'CHECKED_OUT' and roi.reservation_end::date = current_date);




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
        coalesce(sum(oh.amount) filter (where oh.operation_type in ('ADVANCE_PAYMENT', 'FINAL_PAYMENT', 'CORRECTION')), 0) as rental_revenue,
        coalesce(sum(oh.amount) filter (where oh.operation_type = 'LATE_FEE_CHARGE'), 0) as late_fees,
        coalesce(sum(oh.amount) filter (where oh.operation_type = 'DAMAGE_DEDUCTION'), 0) as damage_deductions,
        coalesce(sum(oh.payment_amount) filter (where oh.operation_type in ('DEPOSIT_LOCK', 'DEPOSIT_REFUND')), 0) as deposit_balance
    from operations_history as oh
    join rental_orders as ro on ro.id = oh.order_id
    join customers as c on c.id = ro.customer_id
    group by grouping sets (
        (date_trunc('year', oh.operation_date)::date, date_trunc('quarter', oh.operation_date)::date, date_trunc('month', oh.operation_date)::date, c.client_type),
        (date_trunc('year', oh.operation_date)::date, date_trunc('quarter', oh.operation_date)::date, c.client_type),
        (date_trunc('year', oh.operation_date)::date, c.client_type),
        (date_trunc('year', oh.operation_date)::date, date_trunc('quarter', oh.operation_date)::date, date_trunc('month', oh.operation_date)::date),
        (date_trunc('year', oh.operation_date)::date, date_trunc('quarter', oh.operation_date)::date),
        (date_trunc('year', oh.operation_date)::date),
        ()
    );


create or replace view modelRoiReport as
with unit_counts as (
    select model_id, count(*)::int as unit_count from equipment_units
    group by model_id
),
rental_stats as (
    select eu.model_id, sum(greatest(1, roi.reservation_end::date - roi.reservation_start::date))::int as total_rental_days,
        round(sum(greatest(1, roi.reservation_end::date - roi.reservation_start::date) * roi.daily_wage), 2) as total_revenue
    from rental_order_items as roi
    join rental_orders as ro on ro.id = roi.order_id
    join equipment_units as eu on eu.id = roi.unit_id
    where roi.allocation_status <> 'CANCELLED' and ro.order_status not in ('RESERVED', 'CANCELLED', 'EXPIRED')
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
    coalesce(round(coalesce(rental_stats.total_revenue, 0) * 100.0 / nullif(coalesce(unit_counts.unit_count, 1) * equipment_models.replacement_value, 0), 2), 0) as roi_pct,
    coalesce(round(coalesce(rental_stats.total_revenue, 0) * 100.0 / nullif(sum(coalesce(rental_stats.total_revenue, 0)) over w, 0), 2), 0) as category_revenue_share_pct,
    rank() over (w order by coalesce(rental_stats.total_revenue, 0) desc) as category_rank
from equipment_models
join equipment_categories on equipment_models.category_id = equipment_categories.id
left join unit_counts on equipment_models.id = unit_counts.model_id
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
    with due_orders as (
        select ro.id, ro.customer_id, ro.order_status, ro.rental_cost
        from rental_orders as ro
        left join business_customers as bc on bc.customer_id = ro.customer_id
        where ro.order_status in ('RETURNED', 'CLOSED')  or (ro.order_status = 'CHECKED_OUT' and ro.rental_end < current_timestamp)
        and  bc.customer_id is null or ro.order_status = 'CLOSED'
         or coalesce(ro.actual_end, ro.rental_end::timestamptz) + make_interval(days => bc.deferred_payment_days) < current_timestamp
    ),
    sumClient as (
        select customer_id, count(*) as order_amount, sum(rental_cost) as order_revenue
        from due_orders
        group by customer_id
    ),
    rentalHistory as (
        select d.customer_id,
            coalesce(sum(oh.amount) filter (where oh.operation_type in ('ADVANCE_PAYMENT', 'FINAL_PAYMENT', 'CORRECTION')), 0)
            + coalesce(sum(oh.payment_amount) filter (where oh.operation_type in ('DEPOSIT_LOCK', 'DEPOSIT_REFUND') and d.order_status = 'CLOSED'), 0) as total_paid,
            coalesce(sum(oh.amount) filter (where oh.operation_type in ('LATE_FEE_CHARGE', 'DAMAGE_DEDUCTION')), 0) as total_penalties
        from operations_history as oh
        join due_orders as d on d.id = oh.order_id
        group by d.customer_id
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
