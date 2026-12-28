from datetime import date, datetime, timedelta
import random
from faker import Faker

Faker.seed(42)
random.seed(42)
fake = Faker('pl_PL')
today = date.today()

#customers table
client_type_posibilites = ('INDIVIDUAL', 'BUSINESS')
client_types = random.choices(client_type_posibilites, weights=[75, 25], k=1000)
client_phone_numbers = [fake.unique.numerify('#########') for _ in range(1000)]
email_addresses = [fake.unique.email() for _ in range(1000)]
discounts = [round(random.random() * 25, 2) for _ in range(1000)]
blocked_accounts = [random.random() < 0.1 for _ in range(1000)]
register_date = [fake.date_between(start_date=date(2024, 1, 1), end_date=today) for _ in range(1000)]

#individual_customers table
ind_clients_id = []
first_names = []
middle_names = []
last_names = []
document_series = []
#business_customers table
bus_customer_ids = []
company_names = []
nip_numbers = []
company_addresses = []
credit_limit = []
deferred_payment_days = []

for i in range(1000):
    customer_id = i + 1
    if client_types[i] == 'INDIVIDUAL':
        ind_clients_id.append(customer_id)
        first_names.append(fake.first_name())
        middle_names.append(fake.first_name() if random.random() < 0.25 else None)
        last_names.append(fake.last_name())
        document_series.append(fake.unique.bothify('???######', letters='ABCDEFGHIJKLMNOPQRSTUVWXYZ'))
    else:
        bus_customer_ids.append(customer_id)
        company_names.append(fake.company())
        nip_numbers.append(fake.unique.numerify('##########'))
        company_addresses.append(fake.address().replace('\n', ', '))
        credit_limit.append(round(random.random() * 10000, 2))
        deferred_payment_days.append(random.randint(0, 60))

# technicians table
technician_first_names = [fake.first_name() for _ in range(1000)]
technician_middle_names = [fake.first_name() if random.random() < 0.25 else None for _ in range(1000)]
technician_last_names = [fake.last_name() for _ in range(1000)]
technician_phone_numbers = [fake.unique.numerify('#########') for _ in range(1000)]
technician_email_addresses = [fake.unique.email() for _ in range(1000)]
technician_minimal_hourly_wage = [round(random.uniform(20, 100), 2) for _ in range(1000)]
is_technician_active = [random.random() < 0.9 for _ in range(1000)]


# equipment_categories table
#(category, parent_category_id)
categories = [
    ("Kamery", None),                   # 1
    ("Cyfrowe kamery filmowe", 1),      # 2
    ("Kamery Full-Frame", 2),           # 3
    ("Kamery Super 35", 2),             # 4
    ("Obiektywy", None),                # 5
    ("Obiektywy filmowe (Cine)", 5),    # 6
    ("Obiektywy fotograficzne", 5),     # 7
    ("Audio", None),                    # 8
    ("Mikrofony", 8),                   # 9
    ("Mikrofony kierunkowe", 9),        # 10
    ("Rejestratory dźwięku", 8),        # 11
    ("Oświetlenie", None),              # 12
    ("Lampy LED", 12),                  # 13
    ("Statywy i Stabilizacja", None),   # 14
    ("Gimbale i statywy", 14),          # 15
]


#technician_certifications table

technician_id = [i for i in range(1, 1001)]
categories_ids = [random.choice(range(1, 16)) for _ in range(1000)]
certificate_obtaining_date = [fake.date_between(start_date=date(2020, 1, 1), end_date=date(2024, 12, 31)) for _ in range(1000)]
certificate_expiration_date = [obt + timedelta(days=random.randint(30, 365 * 5)) if random.random() < 0.7 else None for obt in certificate_obtaining_date]
# pricing_rules table
pricing_rules = [(1, 3, 0.00, True), (4, 6, 10.00, True), (7, 9999, 20.00, True), (2, 2, 15.00, False)]

# equipment_models table
model_count = 200

camera_brands = ('Sony', 'Canon', 'RED', 'ARRI')
lens_brands = ('Sigma', 'Canon', 'Sony', 'ARRI')
audio_brands = ('Rode', 'Sennheiser')
lighting_brands = ('Aputure', 'ARRI')
support_brands = ('Sachtler', 'DJI')

full_frame_specifications = (
    {"sensor": "Full-Frame", "mount": "E-mount", "resolution": "4K"},
    {"sensor": "Full-Frame", "mount": "PL", "resolution": "8K"},
)
super35_specifications = (
    {"sensor": "Super 35", "mount": "RF", "resolution": "6K"},
)
camera_specifications = full_frame_specifications + super35_specifications

cinema_lens_specifications = ({"mount": "PL", "aperture": "T1.5"},)
photo_lens_specifications = (
    {"mount": "E-mount", "aperture": "f/2.8"},
    {"mount": "RF", "aperture": "f/1.4"},
)
lens_specifications = cinema_lens_specifications + photo_lens_specifications

microphone_specifications = (
    {"connector": "XLR", "type": "condenser"},
    {"connector": "XLR", "pattern": "supercardioid"},
)
recorder_specifications = ({"connector": "XLR", "channels": 4},)
audio_specifications = microphone_specifications + recorder_specifications

lighting_specifications = (
    {"power": "600W", "mount": "Bowens"},
    {"power": "600W", "mount": "Bowens", "color": "bi-color"},
)
support_specifications = (
    {"max_load_kg": 12, "head": "fluid"},
    {"max_load_kg": 4.5, "type": "gimbal"},
)

category_profiles = {
    1:  (camera_brands, camera_specifications),
    2:  (camera_brands, camera_specifications),
    3:  (camera_brands, full_frame_specifications),
    4:  (camera_brands, super35_specifications),
    5:  (lens_brands, lens_specifications),
    6:  (('Sigma', 'ARRI', 'Canon'), cinema_lens_specifications),
    7:  (('Sigma', 'Sony', 'Canon'), photo_lens_specifications),
    8:  (audio_brands, audio_specifications),
    9:  (audio_brands, microphone_specifications),
    10: (audio_brands, ({"connector": "XLR", "pattern": "supercardioid"},)),
    11: (audio_brands, recorder_specifications),
    12: (lighting_brands, lighting_specifications),
    13: (lighting_brands, lighting_specifications),
    14: (support_brands, support_specifications),
    15: (support_brands, support_specifications),
}

model_category_ids = [random.randint(1, len(categories)) for _ in range(model_count)]
model_manufacturers = [
    random.choice(category_profiles[category_id][0])
    for category_id in model_category_ids
]
model_names = [
    f"{manufacturer} {fake.unique.bothify('??-####', letters='ABCDEFGHJKLMNPQRSTUVWXYZ')}"
    for manufacturer in model_manufacturers
]
daily_rates = [round(random.uniform(40, 900), 2) for _ in range(model_count)]
deposits = [
    0.0 if random.random() < 0.1 else round(daily_rate * random.uniform(2, 6), 2)
    for daily_rate in daily_rates
]
replacement_values = [round(daily_rate * random.uniform(20, 60), 2) for daily_rate in daily_rates]
buffer_hours = [random.choice((0, 12, 24)) for _ in range(model_count)]
technical_documentations = [
    random.choice(category_profiles[category_id][1]) if random.random() < 0.9 else None
    for category_id in model_category_ids
]

# equipment_units table
unit_status_possibilities = ('AVAILABLE', 'DAMAGED', 'MAINTENANCE', 'RETIRED')
unit_model_ids = [(unit_index % model_count) + 1 for unit_index in range(1000)]
serial_numbers = [fake.unique.bothify('SN-########') for _ in range(1000)]
inventory_codes = [f"INV-{unit_index + 1:04d}" for unit_index in range(1000)]
purchase_dates = [fake.date_between(start_date=date(2020, 1, 1), end_date=today - timedelta(days=180)) for _ in range(1000)]
current_statuses = random.choices(unit_status_possibilities, weights=[82, 6, 8, 4], k=1000)
locations = [
    'Serwis' if status == 'MAINTENANCE' else
    'Magazyn' if status == 'DAMAGED' else
    'Archiwum' if status == 'RETIRED' else
    f"Regał {random.choice(('A', 'B', 'C', 'D'))}{random.randint(1, 20)}"
    for status in current_statuses
]

# kit_definitions table
kit_count = 25
kit_themes = ('Filmowy', 'Dokumentalny', 'Wywiad', 'Eventowy', 'Studyjny', 'Plenerowy')
kit_names = [f"Zestaw {random.choice(kit_themes)} #{kit_index + 1}" for kit_index in range(kit_count)]
kit_is_active = [random.random() < 0.9 for _ in range(kit_count)]
kit_discounts = random.choices((5.00, 10.00, 15.00, 20.00, 25.00), k=kit_count)

# kit_items table
kit_item_kit_ids = []
kit_item_model_ids = []
kit_item_subkit_ids = []
kit_item_quantities = []

for kit_id in range(1, kit_count + 1):
    for model_id in random.sample(range(1, model_count + 1), k=random.randint(2, 4)):
        kit_item_kit_ids.append(kit_id)
        kit_item_model_ids.append(model_id)
        kit_item_subkit_ids.append(None)
        kit_item_quantities.append(random.choice((1, 2)))
    # Only kits above 15 include a subkit so subkit_id is always smaller than kit_id and no cycles can occur.
    if kit_id > 15:
        kit_item_kit_ids.append(kit_id)
        kit_item_model_ids.append(None)
        kit_item_subkit_ids.append(random.randint(1, 15))
        kit_item_quantities.append(1)

# equipment_models_history table
reference_now = datetime(today.year, today.month, today.day, 12, 0, 0)
min_partition_date = datetime(2024, 1, 1, 0, 5, 0)
max_partition_date = datetime(max(2028, today.year), 12, 31, 23, 50, 0)

model_history_update_model_ids = []
model_history_update_starts = []
model_history_model_ids = []
model_history_daily_rates = []
model_history_deposits = []
model_history_replacement_values = []
model_history_buffer_hours = []
model_history_valid_periods = []

for model_id in range(1, 61):
    previous_start = datetime.combine(
        fake.date_between(start_date=date(2024, 1, 1), end_date=date(2024, 11, 30)),
        datetime.min.time(),
    )
    change_date = datetime.combine(
        fake.date_between(start_date=date(2025, 1, 15), end_date=date(2026, 6, 30)),
        datetime.min.time(),
    )
    old_daily_rate = round(max(10.0, daily_rates[model_id - 1] * random.uniform(0.80, 0.95)), 2)
    old_deposit = round(deposits[model_id - 1] * random.uniform(0.85, 1.00), 2)
    old_replacement_value = max(old_daily_rate, replacement_values[model_id - 1])

    model_history_update_model_ids.append(model_id)
    model_history_update_starts.append(change_date.strftime('%Y-%m-%d %H:%M:%S+00'))
    model_history_model_ids.append(model_id)
    model_history_daily_rates.append(old_daily_rate)
    model_history_deposits.append(old_deposit)
    model_history_replacement_values.append(old_replacement_value)
    model_history_buffer_hours.append(buffer_hours[model_id - 1])
    model_history_valid_periods.append(
        f"[{previous_start:%Y-%m-%d %H:%M:%S+00}, {change_date:%Y-%m-%d %H:%M:%S+00})"
    )

# equipment_units_history table
unit_history_update_unit_ids = []
unit_history_update_starts = []
unit_history_unit_ids = []
unit_history_statuses = []
unit_history_valid_periods = []

available_unit_ids = [unit_index + 1 for unit_index, status in enumerate(current_statuses) if status == 'AVAILABLE']
non_available_unit_ids = [unit_index + 1 for unit_index, status in enumerate(current_statuses) if status != 'AVAILABLE']
selected_unit_ids = non_available_unit_ids + random.sample(available_unit_ids, k=min(50, len(available_unit_ids)))

for unit_id in selected_unit_ids:
    history_start_date = max(date(2024, 1, 1), purchase_dates[unit_id - 1])
    if history_start_date >= today - timedelta(days=60):
        continue
    change_date = datetime.combine(
        fake.date_between(start_date=history_start_date + timedelta(days=30), end_date=today - timedelta(days=15)),
        datetime.min.time(),
    ).replace(hour=random.randint(8, 18))
    previous_start = datetime.combine(history_start_date, datetime.min.time())
    previous_status = 'MAINTENANCE' if current_statuses[unit_id - 1] == 'AVAILABLE' else 'AVAILABLE'

    unit_history_update_unit_ids.append(unit_id)
    unit_history_update_starts.append(change_date.strftime('%Y-%m-%d %H:%M:%S+00'))
    unit_history_unit_ids.append(unit_id)
    unit_history_statuses.append(previous_status)
    unit_history_valid_periods.append(
        f"[{previous_start:%Y-%m-%d %H:%M:%S+00}, {change_date:%Y-%m-%d %H:%M:%S+00})"
    )

# rental_orders table
order_ids = []
order_idempotency_keys = []
order_customer_ids = []
order_pricing_ids = []
order_statuses = []
order_rental_starts = []
order_rental_ends = []
order_hold_expiry_dates = []
order_actual_starts = []
order_actual_ends = []
order_required_deposits = [0.0] * 1000
order_rental_costs = [0.0] * 1000

order_status_plan = (
    ['CLOSED'] * 450
    + ['RETURNED'] * 200
    + ['CANCELLED'] * 100
    + ['EXPIRED'] * 100
    + ['CHECKED_OUT'] * 60
    + ['CONFIRMED'] * 50
    + ['RESERVED'] * 40
)
random.shuffle(order_status_plan)

month_weights = [4, 4, 6, 8, 14, 16, 18, 17, 14, 7, 5, 5]
earliest_customer_id = min(range(1, 1001), key=lambda candidate_id: register_date[candidate_id - 1])
overdue_count = 0
expired_hold_count = 0

for order_index, order_status in enumerate(order_status_plan):
    order_id = 1000 + order_index

    if order_status in ('CLOSED', 'RETURNED', 'CANCELLED', 'EXPIRED'):
        past_years = tuple(range(2024, today.year + 1))
        year_weights = [30, 35] + [35] * max(1, len(past_years) - 2)
        target_year = random.choices(past_years, weights=year_weights[:len(past_years)], k=1)[0]
        month = random.choices(range(1, 13), weights=month_weights, k=1)[0]
        if target_year == today.year and month > today.month:
            month = today.month
        max_day = max(1, today.day - 13) if (target_year == today.year and month == today.month) else 28 if month == 2 else 30 if month in (4, 6, 9, 11) else 31
        start_date = date(target_year, month, random.randint(1, max_day))
        duration_days = random.choices((1, 2, 3, 4, 5, 6, 7, 10), weights=[20, 25, 18, 12, 8, 6, 7, 4], k=1)[0]
        rental_start = datetime(start_date.year, start_date.month, start_date.day, random.choice((8, 9, 10, 12, 14, 16)), 0)
        rental_end = rental_start + timedelta(days=duration_days, hours=random.choice((0, 2, 4, 6)))
        if rental_end >= reference_now - timedelta(days=1):
            rental_start -= timedelta(days=15)
            rental_end -= timedelta(days=15)
    elif order_status == 'CHECKED_OUT':
        if overdue_count < 15:
            rental_start = reference_now - timedelta(days=random.randint(6, 12), hours=random.randint(0, 6))
            rental_end = reference_now - timedelta(days=random.randint(1, 4), hours=random.randint(1, 8))
            overdue_count += 1
        else:
            rental_start = reference_now - timedelta(days=random.randint(1, 3), hours=random.randint(1, 6))
            rental_end = reference_now + timedelta(days=random.randint(1, 4), hours=random.randint(0, 6))
    elif order_status == 'CONFIRMED' and order_index % 2 == 0:
        rental_start = reference_now.replace(hour=random.choice((8, 10, 12, 14, 16)), minute=0)
        rental_end = rental_start + timedelta(days=random.randint(1, 4))
    else:
        future_date = reference_now.date() + timedelta(days=random.randint(2, 45))
        rental_start = datetime(future_date.year, future_date.month, future_date.day, random.choice((8, 9, 10, 12, 14)), 0)
        rental_end = rental_start + timedelta(days=random.randint(1, 5))

    duration_days = max(1, (rental_end.date() - rental_start.date()).days)
    pricing_id = 1 if duration_days <= 3 else 2 if duration_days <= 6 else 3

    is_active_order = order_status in ('RESERVED', 'CONFIRMED', 'CHECKED_OUT')
    eligible_customer_ids = [
        candidate_id
        for candidate_id in range(1, 1001)
        if register_date[candidate_id - 1] <= rental_start.date()
        and (not is_active_order or not blocked_accounts[candidate_id - 1])
    ]
    if eligible_customer_ids:
        customer_id = random.choice(eligible_customer_ids)
    else:
        unblocked_customer_ids = [
            candidate_id for candidate_id in range(1, 1001) if not blocked_accounts[candidate_id - 1]
        ]
        customer_id = min(unblocked_customer_ids, key=lambda candidate_id: register_date[candidate_id - 1])
        shift_days = (register_date[customer_id - 1] - rental_start.date()).days + 1
        rental_start += timedelta(days=shift_days)
        rental_end += timedelta(days=shift_days)

    hold_expiry_date = None
    actual_start = None
    actual_end = None
    if order_status == 'RESERVED':
        if expired_hold_count < 8:
            hold_expiry_date = reference_now - timedelta(hours=random.randint(1, 12))
            expired_hold_count += 1
        else:
            hold_expiry_date = reference_now + timedelta(hours=random.randint(1, 48))
    elif order_status == 'EXPIRED':
        hold_expiry_date = rental_start - timedelta(hours=random.randint(2, 24))
    elif order_status == 'CHECKED_OUT':
        actual_start = rental_start + timedelta(minutes=random.randint(0, 60))
    elif order_status in ('RETURNED', 'CLOSED'):
        actual_start = rental_start + timedelta(minutes=random.randint(0, 45))
        late_days_choice = random.choices((0, 1, 2, 3), weights=[82, 10, 5, 3], k=1)[0]
        if late_days_choice == 0:
            actual_end = max(actual_start, rental_end - timedelta(minutes=random.randint(0, 60)))
        else:
            actual_end = rental_end + timedelta(days=late_days_choice, hours=random.randint(1, 5))

    order_ids.append(order_id)
    order_idempotency_keys.append(f"gen-order-{order_id}")
    order_customer_ids.append(customer_id)
    order_pricing_ids.append(pricing_id)
    order_statuses.append(order_status)
    order_rental_starts.append(rental_start)
    order_rental_ends.append(rental_end)
    order_hold_expiry_dates.append(hold_expiry_date)
    order_actual_starts.append(actual_start)
    order_actual_ends.append(actual_end)

# rental_order_items table
item_order_ids = []
item_unit_ids = []
item_kit_ids = []
item_reservation_starts = []
item_reservation_ends = []
item_daily_wages = []
item_buffer_hours = []
item_allocation_statuses = []

damaged_or_maintenance_unit_ids = [
    unit_index + 1 for unit_index, status in enumerate(current_statuses) if status in ('DAMAGED', 'MAINTENANCE')
]
active_kit_ids = [kit_index + 1 for kit_index, is_active in enumerate(kit_is_active) if is_active]
expanded_kit_models = {current_kit_id: {} for current_kit_id in range(1, kit_count + 1)}
for entry_kit_id, entry_model_id, entry_subkit_id, entry_quantity in zip(
    kit_item_kit_ids, kit_item_model_ids, kit_item_subkit_ids, kit_item_quantities
):
    if entry_model_id is not None:
        expanded_kit_models[entry_kit_id][entry_model_id] = (
            expanded_kit_models[entry_kit_id].get(entry_model_id, 0) + entry_quantity
        )
    else:
        for subkit_model_id, subkit_quantity in expanded_kit_models[entry_subkit_id].items():
            expanded_kit_models[entry_kit_id][subkit_model_id] = (
                expanded_kit_models[entry_kit_id].get(subkit_model_id, 0) + subkit_quantity * entry_quantity
            )

units_by_model = {current_model_id: [] for current_model_id in range(1, model_count + 1)}
for unit_index, model_id in enumerate(unit_model_ids):
    units_by_model[model_id].append(unit_index + 1)

unit_busy_periods = {}
order_units = {}
reserved_destroyed_count = 0

def has_overlap(busy_periods, resource_id, period_start, period_end):
    return any(
        period_start < busy_end and busy_start < period_end
        for busy_start, busy_end in busy_periods.get(resource_id, [])
    )


for order_index in range(1000):
    order_id = order_ids[order_index]
    order_status = order_statuses[order_index]
    rental_start = order_rental_starts[order_index]
    rental_end = order_rental_ends[order_index]
    pricing_id = order_pricing_ids[order_index]
    customer_id = order_customer_ids[order_index]
    duration_days = max(1, (rental_end.date() - rental_start.date()).days)
    rule_discount = 0.0 if pricing_id == 1 else 10.0 if pricing_id == 2 else 20.0

    is_active_allocation = order_status in ('RESERVED', 'CONFIRMED', 'CHECKED_OUT')
    allocation_status = (
        'CANCELLED' if order_status in ('CANCELLED', 'EXPIRED') else
        'RETURNED' if order_status in ('RETURNED', 'CLOSED') else
        'CHECKED_OUT' if order_status == 'CHECKED_OUT' else
        'RESERVED'
    )

    desired_item_count = random.choices((1, 2, 3, 4), weights=[25, 35, 25, 15], k=1)[0]
    chosen_unit_ids = []
    order_kit_id = None

    # Add 5 future reservations pointing to DAMAGED/MAINTENANCE units for the reservedButDestroyed view.
    if order_status in ('RESERVED', 'CONFIRMED') and rental_start > reference_now and reserved_destroyed_count < 5:
        for _ in range(20):
            candidate_unit_id = random.choice(damaged_or_maintenance_unit_ids)
            blocked_end = rental_end + timedelta(hours=buffer_hours[unit_model_ids[candidate_unit_id - 1] - 1])
            if purchase_dates[candidate_unit_id - 1] <= rental_start.date() and not has_overlap(unit_busy_periods, candidate_unit_id, rental_start, blocked_end):
                chosen_unit_ids.append(candidate_unit_id)
                unit_busy_periods.setdefault(candidate_unit_id, []).append((rental_start, blocked_end))
                reserved_destroyed_count += 1
                break

    # Assign a real active kit with matching models when all kit models have free units.
    if not chosen_unit_ids and active_kit_ids and random.random() < 0.25:
        candidate_kit_id = random.choice(active_kit_ids)
        kit_unit_ids = []
        kit_pending_blocks = []
        kit_fulfilled = True
        for required_model_id, required_quantity in expanded_kit_models[candidate_kit_id].items():
            matched_units = []
            for candidate_unit_id in units_by_model[required_model_id]:
                if len(matched_units) == required_quantity:
                    break
                if candidate_unit_id in kit_unit_ids or purchase_dates[candidate_unit_id - 1] > rental_start.date():
                    continue
                if is_active_allocation and current_statuses[candidate_unit_id - 1] != 'AVAILABLE':
                    continue
                blocked_end = rental_end + timedelta(hours=buffer_hours[required_model_id - 1])
                if is_active_allocation and has_overlap(unit_busy_periods, candidate_unit_id, rental_start, blocked_end):
                    continue
                matched_units.append(candidate_unit_id)
                if is_active_allocation:
                    kit_pending_blocks.append((candidate_unit_id, blocked_end))
            if len(matched_units) < required_quantity:
                kit_fulfilled = False
                break
            kit_unit_ids.extend(matched_units)
        if kit_fulfilled and kit_unit_ids:
            chosen_unit_ids = kit_unit_ids
            order_kit_id = candidate_kit_id
            for pending_unit_id, pending_blocked_end in kit_pending_blocks:
                unit_busy_periods.setdefault(pending_unit_id, []).append((rental_start, pending_blocked_end))

    attempts = 0
    while len(chosen_unit_ids) < desired_item_count and attempts < 80 and order_kit_id is None:
        attempts += 1
        candidate_unit_id = random.choice(available_unit_ids) if is_active_allocation else random.randint(1, 1000)
        if candidate_unit_id in chosen_unit_ids or purchase_dates[candidate_unit_id - 1] > rental_start.date():
            continue
        blocked_end = rental_end + timedelta(hours=buffer_hours[unit_model_ids[candidate_unit_id - 1] - 1])
        if is_active_allocation:
            if has_overlap(unit_busy_periods, candidate_unit_id, rental_start, blocked_end):
                continue
            unit_busy_periods.setdefault(candidate_unit_id, []).append((rental_start, blocked_end))
        chosen_unit_ids.append(candidate_unit_id)

    if not chosen_unit_ids:
        fallback_unit_id = available_unit_ids[0]
        if is_active_allocation:
            for candidate_unit_id in available_unit_ids:
                blocked_end = rental_end + timedelta(hours=buffer_hours[unit_model_ids[candidate_unit_id - 1] - 1])
                if not has_overlap(unit_busy_periods, candidate_unit_id, rental_start, blocked_end):
                    fallback_unit_id = candidate_unit_id
                    unit_busy_periods.setdefault(fallback_unit_id, []).append((rental_start, blocked_end))
                    break
        if purchase_dates[fallback_unit_id - 1] > rental_start.date():
            purchase_dates[fallback_unit_id - 1] = rental_start.date() - timedelta(days=30)
        chosen_unit_ids.append(fallback_unit_id)

    order_units[order_id] = chosen_unit_ids
    kit_discount = kit_discounts[order_kit_id - 1] if order_kit_id is not None else 0.0
    effective_discount = max(rule_discount, discounts[customer_id - 1], kit_discount)

    for unit_id in chosen_unit_ids:
        model_id = unit_model_ids[unit_id - 1]
        daily_rate = daily_rates[model_id - 1]
        order_rental_costs[order_index] += round(daily_rate * duration_days * (1.0 - effective_discount / 100.0), 2)
        order_required_deposits[order_index] += deposits[model_id - 1]

        item_order_ids.append(order_id)
        item_unit_ids.append(unit_id)
        item_kit_ids.append(order_kit_id)
        item_reservation_starts.append(rental_start)
        item_reservation_ends.append(rental_end)
        item_daily_wages.append(daily_rate)
        item_buffer_hours.append(buffer_hours[model_id - 1])
        item_allocation_statuses.append(allocation_status)

    order_required_deposits[order_index] = round(order_required_deposits[order_index], 2)

# order_technicians table
booking_order_ids = []
booking_technician_ids = []
booking_category_ids = []
booking_duty_periods = []
booking_hourly_wages = []
booking_statuses = []

active_technician_ids = [
    current_id for current_id in range(1, 1001) if is_technician_active[current_id - 1]
]
technician_busy_periods = {}

for order_index in range(1000):
    if random.random() < 0.35:
        order_id = order_ids[order_index]
        order_status = order_statuses[order_index]
        rental_start = order_rental_starts[order_index]
        rental_end = order_rental_ends[order_index]
        booking_status = (
            'CANCELLED' if order_status in ('CANCELLED', 'EXPIRED') else
            'COMPLETED' if order_status in ('RETURNED', 'CLOSED') else
            'CONFIRMED' if order_status in ('CONFIRMED', 'CHECKED_OUT') else
            'RESERVED'
        )
        is_active_booking = booking_status in ('RESERVED', 'CONFIRMED')
        for _ in range(25):
            candidate_technician_id = random.choice(active_technician_ids)
            obtaining_date = certificate_obtaining_date[candidate_technician_id - 1]
            expiration_date = certificate_expiration_date[candidate_technician_id - 1]
            if obtaining_date > rental_start.date() or (expiration_date is not None and expiration_date < rental_end.date()):
                continue
            if is_active_booking and has_overlap(technician_busy_periods, candidate_technician_id, rental_start, rental_end):
                continue
            if is_active_booking:
                technician_busy_periods.setdefault(candidate_technician_id, []).append((rental_start, rental_end))
            hourly_wage = technician_minimal_hourly_wage[candidate_technician_id - 1]
            order_rental_costs[order_index] += round(hourly_wage * ((rental_end - rental_start).total_seconds() / 3600.0), 2)

            booking_order_ids.append(order_id)
            booking_technician_ids.append(candidate_technician_id)
            booking_category_ids.append(categories_ids[candidate_technician_id - 1])
            booking_duty_periods.append(f"[{rental_start:%Y-%m-%d %H:%M:%S}, {rental_end:%Y-%m-%d %H:%M:%S})")
            booking_hourly_wages.append(hourly_wage)
            booking_statuses.append(booking_status)
            break

    order_rental_costs[order_index] = round(order_rental_costs[order_index], 2)

# inspections table
inspection_order_ids = []
inspection_unit_ids = []
inspection_types = []
inspection_dates = []
inspection_inspector_names = []
inspection_assessments = []
inspection_fines = []
inspection_notes = []

inspector_names = ('Marek Magazynier', 'Anna Serwisant', 'Tomasz Kowal', 'Ewa Nowak', 'Kamil Zieliński')
order_damage_fines = {}

def add_inspection(target_order_id, target_unit_id, entry_type, entry_datetime, condition_assessment, penalty_amount, entry_note):
    clamped_date = min(max(entry_datetime, min_partition_date), max_partition_date)
    inspection_order_ids.append(target_order_id)
    inspection_unit_ids.append(target_unit_id)
    inspection_types.append(entry_type)
    inspection_dates.append(clamped_date.strftime('%Y-%m-%d %H:%M:%S+00'))
    inspection_inspector_names.append(random.choice(inspector_names))
    inspection_assessments.append(condition_assessment)
    inspection_fines.append(penalty_amount)
    inspection_notes.append(entry_note)


for order_index in range(1000):
    order_id = order_ids[order_index]
    order_status = order_statuses[order_index]
    actual_start = order_actual_starts[order_index]
    actual_end = order_actual_ends[order_index]
    chosen_unit_ids = order_units[order_id]

    if order_status in ('CHECKED_OUT', 'RETURNED', 'CLOSED'):
        for unit_id in chosen_unit_ids:
            add_inspection(
                order_id,
                unit_id,
                'CHECK_OUT',
                actual_start + timedelta(minutes=random.randint(0, 15)),
                'OK',
                0.00,
                {"accessories": ["bateria", "ładowarka"]} if random.random() < 0.6 else None,
            )

    if order_status in ('RETURNED', 'CLOSED'):
        total_damage_fine = 0.0
        for unit_id in chosen_unit_ids:
            inspection_datetime = actual_end + timedelta(minutes=random.randint(5, 30))
            assessment = random.choices(('OK', 'MINOR_WEAR', 'DAMAGED'), weights=[78, 15, 7], k=1)[0]
            model_id = unit_model_ids[unit_id - 1]
            if assessment == 'DAMAGED':
                fine_amount = round(min(replacement_values[model_id - 1], random.uniform(100, 1200)), 2)
                note = {"damage": random.choice(("Pęknięty ekran", "Wgnieciona siatka", "Uszkodzony gwint", "Brak kabla"))}
            elif assessment == 'MINOR_WEAR':
                fine_amount = 0.00
                note = {"comment": "Lekkie ślady użytkowania"}
            else:
                fine_amount = 0.00
                note = None
            total_damage_fine += fine_amount
            add_inspection(order_id, unit_id, 'CHECK_IN', inspection_datetime, assessment, fine_amount, note)
        order_damage_fines[order_id] = round(total_damage_fine, 2)

unit_last_order = {}
for item_order_id, item_unit_id in zip(item_order_ids, item_unit_ids):
    unit_last_order[item_unit_id] = item_order_id

for unit_id in random.sample(list(unit_last_order.keys()), k=min(80, len(unit_last_order))):
    maintenance_date = fake.date_between(start_date=max(date(2024, 1, 1), purchase_dates[unit_id - 1]), end_date=today - timedelta(days=5))
    maintenance_timestamp = datetime.combine(maintenance_date, datetime.min.time()).replace(hour=random.randint(9, 16))
    add_inspection(
        None,
        unit_id,
        'MAINTENANCE',
        maintenance_timestamp,
        'OK',
        0.00,
        {"note": f"Przegląd okresowy {maintenance_date.year}"},
    )

# operations_history table
operation_order_ids = []
operation_idempotency_keys = []
operation_dates = []
operation_amounts = []
operation_payment_methods = []
operation_types = []

payment_methods = ('CASH', 'CARD', 'BANK_TRANSFER', 'PAYPAL', 'OTHER')
business_credit_limits = dict(zip(bus_customer_ids, credit_limit))
business_open_order_totals = {}
for open_customer_id, open_status, open_cost in zip(order_customer_ids, order_statuses, order_rental_costs):
    if open_status in ('RESERVED', 'CONFIRMED', 'CHECKED_OUT', 'RETURNED'):
        business_open_order_totals[open_customer_id] = business_open_order_totals.get(open_customer_id, 0.0) + open_cost
debtor_count = 0

def add_operation(target_order_id, entry_idempotency_key, entry_datetime, entry_amount, entry_payment_method, entry_type):
    clamped_date = min(max(entry_datetime, min_partition_date), max_partition_date)
    operation_order_ids.append(target_order_id)
    operation_idempotency_keys.append(entry_idempotency_key)
    operation_dates.append(clamped_date.strftime('%Y-%m-%d %H:%M:%S+00'))
    operation_amounts.append(entry_amount)
    operation_payment_methods.append(entry_payment_method)
    operation_types.append(entry_type)


for order_index in range(1000):
    order_id = order_ids[order_index]
    order_status = order_statuses[order_index]
    customer_id = order_customer_ids[order_index]
    rental_start = order_rental_starts[order_index]
    rental_end = order_rental_ends[order_index]
    actual_start = order_actual_starts[order_index]
    actual_end = order_actual_ends[order_index]
    rental_cost = order_rental_costs[order_index]
    required_deposit = order_required_deposits[order_index]
    total_damage_fine = order_damage_fines.get(order_id, 0.0)
    chosen_unit_ids = order_units[order_id]

    base_payment_date = rental_start - timedelta(days=random.randint(1, 10))
    payment_method = random.choice(payment_methods)

    if order_status == 'RESERVED' and random.random() < 0.30:
        add_operation(order_id, f"pay-{order_id}-advance", base_payment_date, round(max(1.0, rental_cost * random.uniform(0.10, 0.20)), 2), payment_method, 'ADVANCE_PAYMENT')
    elif order_status == 'CONFIRMED':
        open_total = business_open_order_totals.get(customer_id, 0.0)
        if not (customer_id in business_credit_limits and open_total <= business_credit_limits[customer_id] and random.random() < 0.45):
            add_operation(order_id, f"pay-{order_id}-advance", base_payment_date, round(max(1.0, rental_cost * random.uniform(0.30, 0.50)), 2), payment_method, 'ADVANCE_PAYMENT')
    elif order_status == 'CHECKED_OUT':
        advance_amount = round(max(1.0, rental_cost * random.uniform(0.30, 0.50)), 2)
        add_operation(order_id, f"pay-{order_id}-advance", base_payment_date, advance_amount, payment_method, 'ADVANCE_PAYMENT')
        if required_deposit > 0:
            add_operation(order_id, f"pay-{order_id}-deposit-lock", actual_start - timedelta(minutes=5), required_deposit, 'CARD', 'DEPOSIT_LOCK')
        final_amount = round(rental_cost - advance_amount, 2)
        if random.random() < 0.65 and final_amount > 0:
            add_operation(order_id, f"pay-{order_id}-final", actual_start, final_amount, random.choice(payment_methods), 'FINAL_PAYMENT')
    elif order_status in ('RETURNED', 'CLOSED'):
        advance_amount = round(max(1.0, rental_cost * random.uniform(0.30, 0.50)), 2)
        add_operation(order_id, f"pay-{order_id}-advance", base_payment_date, advance_amount, payment_method, 'ADVANCE_PAYMENT')
        late_fee = 0.0
        if actual_end > rental_end:
            late_days = max(1, (actual_end.date() - rental_end.date()).days)
            late_fee = round(sum(
                min(round(late_days * daily_rates[unit_model_ids[unit_id - 1] - 1], 2), replacement_values[unit_model_ids[unit_id - 1] - 1])
                for unit_id in chosen_unit_ids
            ), 2)
        if order_status == 'RETURNED' and debtor_count < 35 and random.random() < 0.25:
            debtor_count += 1
        else:
            final_amount = round(rental_cost - advance_amount, 2)
            if final_amount > 0:
                add_operation(order_id, f"pay-{order_id}-final", actual_start, final_amount, random.choice(payment_methods), 'FINAL_PAYMENT')
        if required_deposit > 0:
            add_operation(order_id, f"pay-{order_id}-deposit-lock", actual_start + timedelta(minutes=2), required_deposit, 'CARD', 'DEPOSIT_LOCK')
        if total_damage_fine > 0:
            add_operation(order_id, f"pay-{order_id}-damage", actual_end + timedelta(minutes=35), total_damage_fine, 'OTHER', 'DAMAGE_DEDUCTION')
        if late_fee > 0:
            add_operation(order_id, f"pay-{order_id}-late-fee", actual_end + timedelta(minutes=40), late_fee, 'OTHER', 'LATE_FEE_CHARGE')
        if order_status == 'CLOSED':
            total_penalties = round(total_damage_fine + late_fee, 2)
            deposit_refund = round(required_deposit - total_penalties, 2)
            if deposit_refund > 0:
                add_operation(order_id, f"pay-{order_id}-deposit-refund", actual_end + timedelta(minutes=50), deposit_refund, 'CARD', 'DEPOSIT_REFUND')
            elif deposit_refund < 0:
                add_operation(order_id, f"pay-{order_id}-penalty-settlement", actual_end + timedelta(minutes=50), -deposit_refund, random.choice(payment_methods), 'FINAL_PAYMENT')
    elif order_status in ('CANCELLED', 'EXPIRED') and random.random() < 0.08:
        add_operation(order_id, f"pay-{order_id}-advance", base_payment_date, round(max(1.0, rental_cost * 0.10), 2), payment_method, 'ADVANCE_PAYMENT')

correction_orders = [
    (order_index, current_order_id)
    for order_index, (current_order_id, current_status) in enumerate(zip(order_ids, order_statuses))
    if current_status in ('CHECKED_OUT', 'RETURNED')
][:3]

for correction_index, (order_index, correction_order_id) in enumerate(correction_orders):
    correction_amount = round(random.uniform(10.0, 50.0), 2)
    if correction_index == 0:
        correction_amount = -correction_amount
    add_operation(
        correction_order_id,
        f"pay-correction-{correction_index + 1}",
        order_rental_starts[order_index] + timedelta(days=1),
        correction_amount,
        'OTHER',
        'CORRECTION',
    )

