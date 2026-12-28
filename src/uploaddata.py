from psycopg.types.json import Jsonb
from dbconnect import get_connection
import testgenerator

def upload_all():
    with get_connection() as connection:
        with connection.transaction():
            with connection.cursor() as cursor:
                cursor.executemany(
                    "insert into equipment_categories (name, parent_id) values (%s, %s)",
                    testgenerator.categories,
                )
                cursor.executemany(
                    "insert into customers (client_type, phone_number, email_address, discount_rate, blocked_account, register_date) "
                    "values (%s, %s, %s, %s, %s, %s)",
                    zip(
                        testgenerator.client_types,
                        testgenerator.client_phone_numbers,
                        testgenerator.email_addresses,
                        testgenerator.discounts,
                        testgenerator.blocked_accounts,
                        testgenerator.register_date,
                    ),
                )
                cursor.executemany(
                    "insert into individual_customers (clients_id, first_name, middle_name, last_name, document_series) "
                    "values (%s, %s, %s, %s, %s)",
                    zip(
                        testgenerator.ind_clients_id,
                        testgenerator.first_names,
                        testgenerator.middle_names,
                        testgenerator.last_names,
                        testgenerator.document_series,
                    ),
                )

                cursor.executemany(
                    "insert into business_customers (customer_id, company_name, nip_number, company_address, credit_limit, deferred_payment_days) "
                    "values (%s, %s, %s, %s, %s, %s)",
                    zip(
                        testgenerator.bus_customer_ids,
                        testgenerator.company_names,
                        testgenerator.nip_numbers,
                        testgenerator.company_addresses,
                        testgenerator.credit_limit,
                        testgenerator.deferred_payment_days,
                    ),
                )

                cursor.executemany(
                    "insert into technicians (first_name, middle_name, last_name, phone_number, email_address, hourly_wage, is_active) "
                    "values (%s, %s, %s, %s, %s, %s, %s)",
                    zip(
                        testgenerator.technician_first_names,
                        testgenerator.technician_middle_names,
                        testgenerator.technician_last_names,
                        testgenerator.technician_phone_numbers,
                        testgenerator.technician_email_addresses,
                        testgenerator.technician_minimal_hourly_wage,
                        testgenerator.is_technician_active,
                    ),
                )

                cursor.executemany(
                    "insert into technician_certifications (technician_id, category_id, obtaining_certificate_date, certificate_valid_date) "
                    "values (%s, %s, %s, %s)",
                    zip(
                        testgenerator.technician_id,
                        testgenerator.categories_ids,
                        testgenerator.certificate_obtaining_date,
                        testgenerator.certificate_expiration_date,
                    ),
                )

                cursor.executemany(
                    "insert into pricing_rules (min_days, max_days, discount_rate, is_active) values (%s, %s, %s, %s)",
                    testgenerator.pricing_rules,
                )

                cursor.executemany(
                    "insert into equipment_models (model_name, manufacturer, category_id, daily_rate, deposit, replacement_value, buffer_hours, technical_documentation) "
                    "values (%s, %s, %s, %s, %s, %s, %s, %s)",
                    zip(
                        testgenerator.model_names,
                        testgenerator.model_manufacturers,
                        testgenerator.model_category_ids,
                        testgenerator.daily_rates,
                        testgenerator.deposits,
                        testgenerator.replacement_values,
                        testgenerator.buffer_hours,
                        [
                            Jsonb(documentation) if documentation is not None else None
                            for documentation in testgenerator.technical_documentations
                        ],
                    ),
                )

                cursor.executemany(
                    "update equipment_models_history set valid_period = tstzrange(%s, null, '[)') "
                    "where model_id = %s and upper_inf(valid_period)",
                    zip(
                        testgenerator.model_history_update_starts,
                        testgenerator.model_history_update_model_ids,
                    ),
                )

                cursor.executemany(
                    "insert into equipment_models_history (model_id, daily_rate, deposit, replacement_value, buffer_hours, valid_period) "
                    "values (%s, %s, %s, %s, %s, %s)",
                    zip(
                        testgenerator.model_history_model_ids,
                        testgenerator.model_history_daily_rates,
                        testgenerator.model_history_deposits,
                        testgenerator.model_history_replacement_values,
                        testgenerator.model_history_buffer_hours,
                        testgenerator.model_history_valid_periods,
                    ),
                )

                cursor.executemany(
                    "insert into equipment_units (model_id, serial_number, inventory_code, location, purchase_date, current_status) "
                    "values (%s, %s, %s, %s, %s, %s)",
                    zip(
                        testgenerator.unit_model_ids,
                        testgenerator.serial_numbers,
                        testgenerator.inventory_codes,
                        testgenerator.locations,
                        testgenerator.purchase_dates,
                        testgenerator.current_statuses,
                    ),
                )

                cursor.executemany(
                    "update equipment_units_history set valid_period = tstzrange(%s, null, '[)') "
                    "where unit_id = %s and upper_inf(valid_period)",
                    zip(
                        testgenerator.unit_history_update_starts,
                        testgenerator.unit_history_update_unit_ids,
                    ),
                )

                cursor.executemany(
                    "insert into equipment_units_history (unit_id, status, valid_period) values (%s, %s, %s)",
                    zip(
                        testgenerator.unit_history_unit_ids,
                        testgenerator.unit_history_statuses,
                        testgenerator.unit_history_valid_periods,
                    ),
                )

                cursor.executemany(
                    "insert into kit_definitions (kit_name, is_active, discount_rate) values (%s, %s, %s)",
                    zip(
                        testgenerator.kit_names,
                        testgenerator.kit_is_active,
                        testgenerator.kit_discounts,
                    ),
                )

                cursor.executemany(
                    "insert into kit_items (kit_id, model_id, subkit_id, quantity) values (%s, %s, %s, %s)",
                    zip(
                        testgenerator.kit_item_kit_ids,
                        testgenerator.kit_item_model_ids,
                        testgenerator.kit_item_subkit_ids,
                        testgenerator.kit_item_quantities,
                    ),
                )

                cursor.executemany(
                    "insert into rental_orders (id, idempotency_key, customer_id, pricing_id, order_status, rental_start, rental_end, hold_expiry_date, actual_start, actual_end, required_deposit, rental_cost) "
                    "values (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)",
                    zip(
                        testgenerator.order_ids,
                        testgenerator.order_idempotency_keys,
                        testgenerator.order_customer_ids,
                        testgenerator.order_pricing_ids,
                        testgenerator.order_statuses,
                        testgenerator.order_rental_starts,
                        testgenerator.order_rental_ends,
                        testgenerator.order_hold_expiry_dates,
                        testgenerator.order_actual_starts,
                        testgenerator.order_actual_ends,
                        testgenerator.order_required_deposits,
                        testgenerator.order_rental_costs,
                    ),
                )

                cursor.execute("select setval('test_sequence', 1999, true)")

                cursor.executemany(
                    "insert into rental_order_items (order_id, unit_id, kit_id, reservation_start, reservation_end, daily_wage, buffer_hours, allocation_status) "
                    "values (%s, %s, %s, %s, %s, %s, %s, %s)",
                    zip(
                        testgenerator.item_order_ids,
                        testgenerator.item_unit_ids,
                        testgenerator.item_kit_ids,
                        testgenerator.item_reservation_starts,
                        testgenerator.item_reservation_ends,
                        testgenerator.item_daily_wages,
                        testgenerator.item_buffer_hours,
                        testgenerator.item_allocation_statuses,
                    ),
                )

                cursor.executemany(
                    "insert into order_technicians (order_id, technician_id, category_id, duty_period, hourly_wage, booking_status) "
                    "values (%s, %s, %s, %s, %s, %s)",
                    zip(
                        testgenerator.booking_order_ids,
                        testgenerator.booking_technician_ids,
                        testgenerator.booking_category_ids,
                        testgenerator.booking_duty_periods,
                        testgenerator.booking_hourly_wages,
                        testgenerator.booking_statuses,
                    ),
                )

                cursor.executemany(
                    "insert into inspections (order_id, unit_id, inspection_type, inspection_date, inspector_name, assessment, fine, notes) "
                    "values (%s, %s, %s, %s, %s, %s, %s, %s)",
                    zip(
                        testgenerator.inspection_order_ids,
                        testgenerator.inspection_unit_ids,
                        testgenerator.inspection_types,
                        testgenerator.inspection_dates,
                        testgenerator.inspection_inspector_names,
                        testgenerator.inspection_assessments,
                        testgenerator.inspection_fines,
                        [
                            Jsonb(note) if note is not None else None
                            for note in testgenerator.inspection_notes
                        ],
                    ),
                )
                cursor.executemany(
                    "insert into operations_history (order_id, idempotency_key, operation_date, amount, payment_method, operation_type) "
                    "values (%s, %s, %s, %s, %s, %s)",
                    zip(
                        testgenerator.operation_order_ids,
                        testgenerator.operation_idempotency_keys,
                        testgenerator.operation_dates,
                        testgenerator.operation_amounts,
                        testgenerator.operation_payment_methods,
                        testgenerator.operation_types,
                    ),
                )
                cursor.execute(
                    "insert into payment_idempotency_keys (idempotency_key, order_id, payment_id) "
                    "select idempotency_key, order_id, id from operations_history"
                )
if __name__ == "__main__":
    upload_all()