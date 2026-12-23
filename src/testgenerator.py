from datetime import date, timedelta
import random
from faker import Faker

Faker.seed(42)
random.seed(42)
fake = Faker('pl_PL')

#customers table
client_type_posibilites = ('INDIVIDUAL', 'BUSINESS')
client_types = random.choices(client_type_posibilites, weights=[75, 25], k=1000)
client_phone_numbers = [fake.unique.numerify('#########') for _ in range(1000)]
email_addresses = [fake.unique.email() for _ in range(1000)]
discounts = [round(random.random() * 25, 2) for _ in range(1000)]
blocked_accounts = [random.random() < 0.1 for _ in range(1000)]
register_date = [fake.date_between(start_date=date(2024, 1, 1), end_date=date(2026, 12, 31)) for _ in range(1000)]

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
purchase_dates = [fake.date_between(start_date=date(2020, 1, 1), end_date=date(2026, 6, 30)) for _ in range(1000)]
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

# equipment_units_history table

# rental_orders table

# rental_order_items table

# order_technicians table

# inspections table

# operations_history table


