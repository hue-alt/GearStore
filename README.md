# GearStore

**[English](#english) | [Polski](#polski)**

---

## English

GearStore is a backend and relational database project for managing a film, audio, and lighting equipment rental store (B2C and B2B). Most business rules, concurrency guarantees, and financial settlements live directly in **PostgreSQL 17** (triggers, `EXCLUDE USING GIST` constraints, PL/pgSQL procedures, range partitions, and reporting views), exposed over HTTP through a thin **FastAPI** service.

- **Interactive API documentation (Swagger UI):** [http://127.0.0.1:8000/docs](http://127.0.0.1:8000/docs) *(when running locally)*
- **Project Architecture (GitDiagram):** [https://gitdiagram.com/hue-alt/gearstore](https://gitdiagram.com/hue-alt/gearstore)

### Tech Stack

- **Database:** PostgreSQL 17
- **Backend:** Python 3.12+, FastAPI, Pydantic, `psycopg` v3, Uvicorn
- **Testing & Data Generation:** `pytest`, FastAPI `TestClient`, Faker (`pl_PL`)
- **Infrastructure & CI:** Docker Compose (`postgres:17-alpine`), GitHub Actions

### Project Architecture

The interactive project architecture diagram is available on GitDiagram: [https://gitdiagram.com/hue-alt/gearstore](https://gitdiagram.com/hue-alt/gearstore).

### Repository Layout

```text
GearStore/
├── sql/
│   ├── 01_schema.sql                   # Tables, constraints, GiST exclusions, range partitions
│   ├── 02_views_and_queries.sql        # Reporting views and read/analytic SQL functions
│   ├── 03_triggers_and_procedures.sql  # State triggers and transactional PL/pgSQL functions
│   └── 04_indexes_and_roles.sql        # B-tree, GIN, GiST, partial indexes and database roles
├── src/
│   ├── dbconnect.py                    # PostgreSQL connection helper (.env)
│   ├── schemas.py                      # Pydantic request models
│   ├── api.py                          # FastAPI application (24 endpoints)
│   ├── testgenerator.py                # Deterministic Faker dataset generator
│   └── uploaddata.py                   # Bulk transactional database loader
├── tests/
│   ├── test_db.py                      # Database rules, idempotency, concurrency & happy-path tests
│   └── test_api.py                     # HTTP endpoint and error-mapping tests (TestClient)
├── benchmarks/
│   ├── seed.sql                        # Large synthetic dataset generator (generate_series)
│   └── benchmark.sql                   # EXPLAIN (ANALYZE, BUFFERS) benchmark queries
├── docs/
│   └── erd.png                         # Database ERD generated with dbdiagram.io
├── clear.sql                           # Full schema teardown script
├── docker-compose.yml                  # Local PostgreSQL 17 setup with auto-initialized SQL
└── .github/workflows/ci.yml            # Automated CI pipeline on PostgreSQL 17
```

### Key Database Features

- **Zero double-booking (`EXCLUDE USING GIST`):** `rental_order_items` computes a stored `tsrange` (`blocked_period`) that automatically appends each model's turnaround `buffer_hours` to `reservation_end`. GiST exclusion constraints prevent overlapping active bookings for both physical units and technicians, as well as overlapping day tiers in active `pricing_rules`.
- **Concurrency-safe allocation & idempotency:** `placeOrder` locks candidate units with `FOR UPDATE OF eu SKIP LOCKED` so concurrent requests for a multi-unit model pick separate physical units instead of colliding. Both `placeOrder` and `payment_confirmation` handle concurrent duplicate requests atomically via `ON CONFLICT` and `payment_idempotency_keys`.
- **Strict order lifecycle & financial settlement:** `rental_orders_trigger` enforces allowed transitions (`RESERVED → CONFIRMED → CHECKED_OUT → RETURNED → CLOSED`, plus `CANCELLED` / `EXPIRED`):
  - `CONFIRMED` requires a 30% advance payment (or an active B2B customer within their `credit_limit`).
  - `CHECKED_OUT` requires full `DEPOSIT_LOCK` coverage and verifies all assigned units are currently `AVAILABLE`.
  - `CLOSED` verifies that rental charges and penalties (`LATE_FEE_CHARGE`, `DAMAGE_DEDUCTION`) are fully paid and any unused deposit has been refunded (`DEPOSIT_REFUND`).
- **Immutable financial ledger & partitioning:** `operations_history` blocks `UPDATE` and `DELETE` via trigger — adjustments must be recorded as signed `CORRECTION` entries. Both `operations_history` and `inspections` are range-partitioned by year (`2024`–`2028` + default partition).
- **Temporal audit history:** Changes to `equipment_models` pricing/buffers and `equipment_units` statuses automatically maintain `tstzrange` validity intervals in `equipment_models_history` and `equipment_units_history`, queried at any point in time via `archivedInspections(unit_id, timestamp)`.
- **Recursive hierarchies & subtype integrity:** Recursive CTEs expand nested equipment kits (`getKitItems`), block cycles in `kit_items` and `equipment_categories`, and validate technician certifications up the category tree. Composite foreign keys `(id, client_type)` guarantee B2C (`individual_customers`) and B2B (`business_customers`) records can never be mixed.
- **Database roles & permissions:** `client`, `worker`, and `auditor` roles follow least-privilege grants, mutating order state through `SECURITY DEFINER` procedures rather than direct `UPDATE` access on order tables.

### Database Schema (ERD)

Database diagram created with [dbdiagram.io](https://dbdiagram.io) from `sql/01_schema.sql` (showing all 19 base tables and relationships):

![GearStore database schema (ERD) created with dbdiagram.io](docs/erd.png)

### Quick Start

1. Copy environment variables:
   ```bash
   cp .env.example .env
   ```
   Adjust `DB_PORT` or `DB_PASSWORD` in `.env` if needed.

2. Start PostgreSQL 17 with Docker Compose (automatically executes `sql/01_schema.sql` through `sql/04_indexes_and_roles.sql`):
   ```bash
   docker compose up -d
   ```

3. Install Python dependencies and load deterministic sample data:
   ```bash
   python3 -m venv .venv
   source .venv/bin/activate
   pip install -r requirements.txt
   python src/uploaddata.py
   ```

4. Run the FastAPI server and open Swagger UI at **[http://127.0.0.1:8000/docs](http://127.0.0.1:8000/docs)**:
   ```bash
   uvicorn src.api:app --reload
   ```

### API Endpoints

Full request/response schemas are available in Swagger UI at [http://127.0.0.1:8000/docs](http://127.0.0.1:8000/docs).

| Method | Path | Description |
|---|---|---|
| `GET` | `/health` | Database connectivity health check (`SELECT 1`) |
| `GET` | `/reports/today` | Today's scheduled check-outs (`CONFIRMED`) and check-ins (`CHECKED_OUT`) |
| `GET` | `/reports/overdue` | Currently overdue rentals with accrued late fees capped at replacement value |
| `GET` | `/reports/at-risk` | Upcoming reservations assigned to damaged, retired, or in-maintenance units |
| `GET` | `/reports/revenue` | Revenue, penalties, and deposit balances across `GROUPING SETS` (year/quarter/month, B2C/B2B) |
| `GET` | `/reports/roi` | Per-model rental days, revenue, damage fines, ROI %, and category rank |
| `GET` | `/reports/borrowers` | Customers with due unpaid balances (accounting for B2B `deferred_payment_days`) |
| `GET` | `/reports/calendar` | Daily count of occupied units between `start` and `end` dates |
| `GET` | `/units/available` | Available physical units for a `[start, end)` window including turnaround buffers |
| `GET` | `/units/{unit_id}/history` | Historical unit status and model pricing at a given timestamp (`archivedInspections`) |
| `GET` | `/kits/{kit_id}` | Recursively flattened model quantities inside a kit (`getKitItems`) |
| `GET` | `/orders/{order_id}` | Full order details with allocated items, technicians, ledger entries, and inspections |
| `POST` | `/customers/individual` | Register a B2C customer (`customers` + `individual_customers`) |
| `POST` | `/customers/business` | Register a B2B customer (`customers` + `business_customers`) |
| `POST` | `/units` | Add a physical equipment unit |
| `PATCH` | `/units/{unit_id}/status` | Update unit status (automatically logged to `equipment_units_history`) |
| `DELETE` | `/technicians/{technician_id}/certifications/{category_id}` | Revoke a technician's category certification |
| `POST` | `/orders` | Atomically reserve models/kits and certified technicians (`placeOrder`) |
| `POST` | `/orders/{order_id}/payments` | Record an idempotent payment, deposit lock/refund, or correction (`payment_confirmation`) |
| `POST` | `/orders/{order_id}/checkout` | Hand out equipment after verifying deposit lock and unit availability (`checkout_order`) |
| `POST` | `/orders/{order_id}/return` | Process equipment return, `CHECK_IN` inspections, damage fines, and late fees (`reservation_return`) |
| `POST` | `/orders/{order_id}/close` | Close a returned order once all balances and deposit refunds are settled (`close_order`) |
| `POST` | `/orders/{order_id}/cancel` | Cancel a `RESERVED` or `CONFIRMED` order and release unit/technician GiST locks (`cancel_order`) |
| `POST` | `/orders/expire` | Expire overdue unpaid `RESERVED` holds (`CALL cancel_expired_orders()`) |

PostgreSQL constraint and trigger errors are mapped to HTTP `400` (validation/state transition errors), `404` (missing resource), and `409` (uniqueness or GiST overlap conflicts).

### Running Tests & CI

```bash
pytest -v
```

- **`tests/test_db.py`:** state machine transitions, B2C advance requirement, immutable ledger (`UPDATE`/`DELETE` blocked), recursive kit cycle detection, turnaround buffer overlap (`ExclusionViolation`), idempotency of `placeOrder` and `payment_confirmation`, hold expiration, a **10-thread concurrent booking race** (`threading.Barrier`), and the complete financial happy path (`RESERVED → CONFIRMED → CHECKED_OUT → RETURNED → CLOSED`).
- **`tests/test_api.py`:** all reporting endpoints, Pydantic `422` validation, `400`/`404`/`409` PostgreSQL error mapping, and lock release on order cancellation.
- **GitHub Actions (`.github/workflows/ci.yml`):** spins up `postgres:17-alpine`, verifies the `sql/01..04 → clear.sql → sql/01..04` reset cycle, seeds with `uploaddata.py`, and runs `pytest -v`.

### Index Benchmark (`EXPLAIN (ANALYZE, BUFFERS)`)

`benchmarks/seed.sql` populates a larger dataset via `generate_series` (10,000 models, 10,000 units, 51,000 unit history ranges, 100,000 orders, 50,000 order items, and 150,000 partitioned ledger operations). Run `sql/01..03` + `benchmarks/seed.sql`, execute `benchmarks/benchmark.sql`, then apply `sql/04_indexes_and_roles.sql` + `ANALYZE;` and re-run `benchmarks/benchmark.sql`.

Measured results on `postgres:17-alpine` (warm buffer cache):

| # | Query | Target Index | Before (Plan / Time / Buffers) | After (Plan / Time / Buffers) | Speedup |
|---|---|---|---|---|---|
| 1 | Expired `RESERVED` holds (`rental_orders`, 100k rows) | `idx_rental_orders_reserved_hold` *(partial covering)* | `Seq Scan` / **4.149 ms** / 1,538 | `Bitmap Heap Scan` / **0.532 ms** / 839 *(index: 6)* | **7.8×** |
| 2 | Order payment lookup (`operations_history`, 150k rows) | `idx_operations_history_order_id` *(composite B-tree, partitioned)* | `Seq Scan` / **5.933 ms** / 1,746 | `Index Scan` / **0.049 ms** / 9 | **121×** |
| 3 | JSONB specification filter `{"mount": "PL"}` (`equipment_models`, 10k rows) | `idx_equipment_models_tech_doc` *(GIN)* | `Seq Scan` / **1.167 ms** / 154 | `Bitmap Heap Scan` / **0.173 ms** / 109 *(index: 9)* | **6.7×** |
| 4 | Point-in-time status lookup (`equipment_units_history`, 51k rows) | `idx_equipment_units_history_period` *(GiST)* | `Seq Scan` / **3.487 ms** / 435 | `Index Scan` / **0.034 ms** / 4 | **103×** |
| 5 | Available units for a model (`getAvailableUnits`, 10k units / 50k bookings) | `idx_equipment_units_model_id` *(B-tree + GiST exclusion)* | `Seq Scan` + `Index Only Scan` / **0.458 ms** / 129 | `Bitmap Index Scan` + `Index Only Scan` / **0.087 ms** / 27 | **5.3×** |

---

## Polski

GearStore to projekt bazodanowo-backendowy do obsługi wypożyczalni sprzętu filmowego, audio i oświetleniowego (dla klientów B2C i B2B). Większość logiki biznesowej, zabezpieczeń współbieżności i rozliczeń finansowych znajduje się bezpośrednio w **PostgreSQL 17** (triggery, ograniczenia `EXCLUDE USING GIST`, procedury PL/pgSQL, partycjonowanie zakresowe i widoki raportowe), a cienka warstwa **FastAPI** wystawia ją przez HTTP.

- **Dokumentacja API (Swagger UI):** [http://127.0.0.1:8000/docs](http://127.0.0.1:8000/docs) *(po uruchomieniu lokalnym)*
- **Architektura projektu (GitDiagram):** [https://gitdiagram.com/hue-alt/gearstore](https://gitdiagram.com/hue-alt/gearstore)
- **Schemat bazy danych (ERD):** wykonany w [dbdiagram.io](https://dbdiagram.io) — obrazek [docs/erd.png](docs/erd.png) znajduje się powyżej w sekcji angielskiej.

### Najważniejsze elementy bazy danych

- **Brak podwójnych rezerwacji (`EXCLUDE USING GIST`):** kolumna generowana `blocked_period` (`tsrange`) automatycznie dolicza bufor serwisowy `buffer_hours` do końca rezerwacji. Indeksy GiST blokują nakładanie się rezerwacji sprzętu, techników oraz aktywnych progów dni w `pricing_rules`.
- **Bezpieczna współbieżność i idempotencja:** `placeOrder` rezerwuje egzemplarze z `FOR UPDATE OF eu SKIP LOCKED`, dzięki czemu równoległe zamówienia na ten sam model dostają różne wolne sztuki. Idempotencja zamówień i płatności działa atomowo (`ON CONFLICT` + osobna tabela `payment_idempotency_keys`).
- **Kontrola cyklu życia i rozliczeń:** trigger `rental_orders_trigger` pilnuje dozwolonych przejść statusów (`RESERVED → CONFIRMED → CHECKED_OUT → RETURNED → CLOSED` oraz `CANCELLED` / `EXPIRED`): wymaga 30% zaliczki (lub limitu B2B) przy `CONFIRMED`, pełnej kaucji i statusu `AVAILABLE` przy `CHECKED_OUT` oraz pełnego rozliczenia opłat, kar i zwrotu nadwyżki kaucji przy `CLOSED`.
- **Niezmienna księga finansowa i partycje:** `operations_history` blokuje `UPDATE` i `DELETE` (korekty zapisuje się jako podpisane wpisy `CORRECTION`). Zarówno `operations_history`, jak i `inspections` są partycjonowane rocznie (`2024`–`2028` + partycja domyślna).
- **Historia zmian i hierarchie:** zmiany cen modeli i statusów egzemplarzy automatycznie zapisują przedziały `tstzrange` w tabelach `*_history` (odczyt przez `archivedInspections`). Rekurencyjne CTE rozwijają zagnieżdżone zestawy (`getKitItems`), blokują cykle w zestawach i kategoriach oraz sprawdzają certyfikaty techników w górę drzewa kategorii.
- **Role i uprawnienia:** role `client`, `worker` i `auditor` działają na zasadzie najmniejszych uprawnień i zmieniają stan zamówień wyłącznie przez funkcje `SECURITY DEFINER`.

### Uruchomienie krok po kroku

```bash
cp .env.example .env
docker compose up -d

python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
python src/uploaddata.py

uvicorn src.api:app --reload
```

Po starcie wejdź na [http://127.0.0.1:8000/docs](http://127.0.0.1:8000/docs) (Swagger UI).

### Testy, CI i benchmarki

- `pytest -v` uruchamia **20 testów** z `tests/test_db.py` (triggery, niezmienny ledger, bufor GIST, cykle w zestawach, idempotencja, wygaszanie rezerwacji, wyścig 10 wątków oraz pełny scenariusz `RESERVED → CLOSED`) i `tests/test_api.py` (endpointy raportowe, walidacja Pydantic `422`, mapowanie błędów PostgreSQL na `400`/`404`/`409` oraz zwalnianie blokad po anulowaniu).
- Pipeline GitHub Actions (`.github/workflows/ci.yml`) stawia czystego `postgres:17-alpine`, sprawdza cykl `sql/01..04 → clear.sql → sql/01..04`, ładuje dane przez `uploaddata.py` i odpala `pytest -v`.
- Tabela wszystkich 24 endpointów oraz szczegółowe wyniki 5 benchmarków `EXPLAIN (ANALYZE, BUFFERS)` (przyspieszenia **5.3×–121×** po dodaniu indeksów z `sql/04_indexes_and_roles.sql`) znajdują się w części angielskiej powyżej.
