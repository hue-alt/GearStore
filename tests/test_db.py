from concurrent.futures import ThreadPoolExecutor
import threading
import pytest
from psycopg import errors
from psycopg.types.json import Jsonb
from src.dbconnect import get_connection


def test_closed_status():
    with get_connection() as connection:
        with connection.cursor() as cursor:
            for status in ("CLOSED", "CANCELLED", "EXPIRED"):
                with pytest.raises(errors.RaiseException):
                    with connection.transaction():
                        cursor.execute(
                            """
                            update rental_orders
                            set order_status = 'RESERVED'
                            where id = (
                                select id from rental_orders
                                where order_status = %s
                                order by id limit 1
                            )
                            """,
                            (status,),
                        )
        connection.rollback()


def test_skip_status():
    with get_connection() as connection:
        with connection.cursor() as cursor:
            with pytest.raises(errors.RaiseException):
                cursor.execute(
                    """
                    update rental_orders
                    set order_status = 'CHECKED_OUT'
                    where id = (
                        select id from rental_orders
                        where order_status = 'RESERVED'
                        order by id limit 1
                    )
                    """
                )
        connection.rollback()


def test_b2c_no_deposit():
    with get_connection() as connection:
        with connection.cursor() as cursor:
            cursor.execute(
                """
                select id from customers
                where client_type = 'INDIVIDUAL'
                  and not blocked_account
                order by id limit 1
                """
            )
            customer_id = cursor.fetchone()[0]

            cursor.execute(
                """
                insert into rental_orders (
                    idempotency_key, customer_id, pricing_id,
                    order_status, rental_start, rental_end,
                    required_deposit, rental_cost
                )
                values (
                    'pytest-b2c-no-deposit', %s, 1,
                    'RESERVED', '2028-09-01 10:00:00',
                    '2028-09-03 10:00:00', 200.00, 500.00
                )
                """,
                (customer_id,),
            )

            with pytest.raises(errors.RaiseException):
                with connection.transaction():
                    cursor.execute(
                        """
                        update rental_orders
                        set order_status = 'CONFIRMED'
                        where idempotency_key = 'pytest-b2c-no-deposit'
                        """
                    )
        connection.rollback()


def test_ledger_update():
    with get_connection() as connection:
        with connection.cursor() as cursor:
            with pytest.raises(errors.RaiseException):
                cursor.execute(
                    """
                    update operations_history
                    set amount = 999.00
                    where id = (
                        select id from operations_history
                        order by id limit 1
                    )
                    """
                )
        connection.rollback()


def test_ledger_delete():
    with get_connection() as connection:
        with connection.cursor() as cursor:
            with pytest.raises(errors.RaiseException):
                cursor.execute(
                    """
                    delete from operations_history
                    where id = (
                        select id from operations_history
                        order by id limit 1
                    )
                    """
                )
        connection.rollback()


def test_kit_cycle():
    with get_connection() as connection:
        with connection.cursor() as cursor:
            with pytest.raises(errors.RaiseException):
                cursor.execute(
                    """
                    insert into kit_items (
                        kit_id, model_id, subkit_id, quantity
                    )
                    select subkit_id, null, kit_id, 1
                    from kit_items
                    where subkit_id is not null
                    order by id limit 1
                    """
                )
        connection.rollback()


def test_overlap_buffer():
    with get_connection() as connection:
        with connection.cursor() as cursor:
            cursor.execute(
                """
                select id from customers
                where not blocked_account
                order by id limit 1
                """
            )
            customer_id = cursor.fetchone()[0]

            cursor.execute("select id from equipment_units order by id limit 1")
            unit_id = cursor.fetchone()[0]

            cursor.execute(
                """
                insert into rental_orders (
                    idempotency_key, customer_id, order_status,
                    rental_start, rental_end,
                    required_deposit, rental_cost
                )
                values (
                    'pytest-overlap-a', %s, 'RESERVED',
                    '2028-06-01 10:00:00', '2028-06-01 18:00:00',
                    500.00, 500.00
                )
                returning id
                """,
                (customer_id,),
            )
            order_a = cursor.fetchone()[0]

            cursor.execute(
                """
                insert into rental_orders (
                    idempotency_key, customer_id, order_status,
                    rental_start, rental_end,
                    required_deposit, rental_cost
                )
                values (
                    'pytest-overlap-b', %s, 'RESERVED',
                    '2028-06-02 10:00:00', '2028-06-04 10:00:00',
                    500.00, 500.00
                )
                returning id
                """,
                (customer_id,),
            )
            order_b = cursor.fetchone()[0]

            cursor.execute(
                """
                insert into rental_order_items (
                    order_id, unit_id, reservation_start,
                    reservation_end, daily_wage,
                    buffer_hours, allocation_status
                )
                values (
                    %s, %s, '2028-06-01 10:00:00',
                    '2028-06-01 18:00:00', 650.00, 24, 'RESERVED'
                )
                """,
                (order_a, unit_id),
            )

            with pytest.raises(errors.ExclusionViolation):
                with connection.transaction():
                    cursor.execute(
                        """
                        insert into rental_order_items (
                            order_id, unit_id, reservation_start,
                            reservation_end, daily_wage,
                            buffer_hours, allocation_status
                        )
                        values (
                            %s, %s, '2028-06-02 10:00:00',
                            '2028-06-04 10:00:00', 650.00, 24, 'RESERVED'
                        )
                        """,
                        (order_b, unit_id),
                    )
        connection.rollback()


def test_place_order_idempotent():
    with get_connection() as connection:
        with connection.cursor() as cursor:
            cursor.execute(
                """
                select id from customers
                where not blocked_account
                order by id limit 1
                """
            )
            customer_id = cursor.fetchone()[0]

            cursor.execute(
                """
                select model_id from equipment_units
                where current_status = 'AVAILABLE'
                order by model_id limit 1
                """
            )
            model_id = cursor.fetchone()[0]
            items = Jsonb([{"model_id": model_id, "quantity": 1}])

            cursor.execute(
                """
                select placeOrder(
                    %s, '2028-03-10 10:00:00', '2028-03-12 10:00:00',
                    'pytest-idemp-order', %s
                )
                """,
                (customer_id, items),
            )
            first_order_id = cursor.fetchone()[0]

            cursor.execute(
                """
                select placeOrder(
                    %s, '2028-03-10 10:00:00', '2028-03-12 10:00:00',
                    'pytest-idemp-order', %s
                )
                """,
                (customer_id, items),
            )
            second_order_id = cursor.fetchone()[0]

            cursor.execute(
                """
                select count(*) from rental_orders
                where idempotency_key = 'pytest-idemp-order'
                """
            )
            order_count = cursor.fetchone()[0]

            assert first_order_id == second_order_id
            assert order_count == 1
        connection.rollback()


def test_payment_idempotent():
    with get_connection() as connection:
        with connection.cursor() as cursor:
            cursor.execute(
                """
                select id from customers
                where not blocked_account
                order by id limit 1
                """
            )
            customer_id = cursor.fetchone()[0]

            cursor.execute(
                """
                select model_id from equipment_units
                where current_status = 'AVAILABLE'
                order by model_id limit 1
                """
            )
            model_id = cursor.fetchone()[0]
            items = Jsonb([{"model_id": model_id, "quantity": 1}])

            cursor.execute(
                """
                select placeOrder(
                    %s, '2028-03-15 10:00:00', '2028-03-17 10:00:00',
                    'pytest-idemp-pay-order', %s
                )
                """,
                (customer_id, items),
            )
            order_id = cursor.fetchone()[0]

            cursor.execute(
                """
                select payment_confirmation(
                    %s, 50.00, 'CARD', 'ADVANCE_PAYMENT',
                    'pytest-idemp-pay'
                )
                """,
                (order_id,),
            )
            first_payment_id = cursor.fetchone()[0]

            cursor.execute(
                """
                select payment_confirmation(
                    %s, 50.00, 'CARD', 'ADVANCE_PAYMENT',
                    'pytest-idemp-pay'
                )
                """,
                (order_id,),
            )
            second_payment_id = cursor.fetchone()[0]

            cursor.execute(
                """
                select count(*) from operations_history
                where idempotency_key = 'pytest-idemp-pay'
                """
            )
            payment_count = cursor.fetchone()[0]

            assert first_payment_id == second_payment_id
            assert payment_count == 1
        connection.rollback()


def test_cancel_expired():
    with get_connection() as connection:
        with connection.cursor() as cursor:
            cursor.execute(
                """
                select id from customers
                where not blocked_account
                order by id limit 1
                """
            )
            customer_id = cursor.fetchone()[0]

            cursor.execute(
                """
                select model_id from equipment_units
                where current_status = 'AVAILABLE'
                order by model_id limit 1
                """
            )
            model_id = cursor.fetchone()[0]
            items = Jsonb([{"model_id": model_id, "quantity": 1}])

            cursor.execute(
                """
                select placeOrder(
                    %s, '2028-04-10 10:00:00', '2028-04-12 10:00:00',
                    'pytest-expired-order', %s
                )
                """,
                (customer_id, items),
            )
            order_id = cursor.fetchone()[0]

            cursor.execute(
                """
                update rental_orders
                set hold_expiry_date = current_timestamp - interval '1 hour'
                where id = %s
                """,
                (order_id,),
            )
            cursor.execute("call cancel_expired_orders()")

            cursor.execute(
                "select order_status from rental_orders where id = %s",
                (order_id,),
            )
            order_status = cursor.fetchone()[0]

            cursor.execute(
                """
                select allocation_status from rental_order_items
                where order_id = %s
                """,
                (order_id,),
            )
            allocation_status = cursor.fetchone()[0]

            assert order_status == "EXPIRED"
            assert allocation_status == "CANCELLED"
        connection.rollback()


def test_concurrent_race():
    model_id = None
    unit_id = None
    customer_id = None

    try:
        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(
                    """
                    select id from customers
                    where not blocked_account
                    order by id limit 1
                    """
                )
                customer_id = cursor.fetchone()[0]

                cursor.execute(
                    """
                    insert into equipment_models (
                        model_name, manufacturer, category_id,
                        daily_rate, deposit, replacement_value,
                        buffer_hours
                    )
                    values (
                        'Pytest Race Model', 'Sony', 1,
                        500.00, 1000.00, 5000.00, 24
                    )
                    returning id
                    """
                )
                model_id = cursor.fetchone()[0]

                cursor.execute(
                    """
                    insert into equipment_units (
                        model_id, serial_number, inventory_code,
                        location, purchase_date, current_status
                    )
                    values (
                        %s, 'PYTEST-RACE-SN', 'PYTEST-RACE-INV',
                        'Test', '2024-01-01', 'AVAILABLE'
                    )
                    returning id
                    """,
                    (model_id,),
                )
                unit_id = cursor.fetchone()[0]
            connection.commit()

        barrier = threading.Barrier(10)
        items = Jsonb([{"model_id": model_id, "quantity": 1}])

        def try_book(thread_index):
            with get_connection() as thread_connection:
                try:
                    barrier.wait(timeout=10)
                    with thread_connection.cursor() as thread_cursor:
                        thread_cursor.execute(
                            """
                            select placeOrder(
                                %s, '2028-11-10 10:00:00',
                                '2028-11-12 10:00:00', %s, %s
                            )
                            """,
                            (customer_id, f"pytest-race-{thread_index}", items),
                        )
                        order_id = thread_cursor.fetchone()[0]
                    thread_connection.commit()
                    return ("ok", order_id)
                except (errors.RaiseException, errors.ExclusionViolation) as error:
                    thread_connection.rollback()
                    return ("error", str(error))

        with ThreadPoolExecutor(max_workers=10) as executor:
            results = list(executor.map(try_book, range(10)))

        successes = [item for item in results if item[0] == "ok"]
        failures = [item for item in results if item[0] == "error"]

        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(
                    """
                    select count(*) from rental_order_items
                    where unit_id = %s
                      and allocation_status in ('RESERVED', 'CHECKED_OUT')
                    """,
                    (unit_id,),
                )
                active_allocations = cursor.fetchone()[0]

        assert len(successes) == 1
        assert len(failures) == 9
        assert active_allocations == 1
    finally:
        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(
                    """
                    delete from rental_order_items
                    where order_id in (
                        select id from rental_orders
                        where idempotency_key like 'pytest-race-%'
                    )
                    """
                )
                cursor.execute(
                    """
                    delete from rental_orders
                    where idempotency_key like 'pytest-race-%'
                    """
                )
                if unit_id is not None:
                    cursor.execute(
                        "delete from equipment_units_history where unit_id = %s",
                        (unit_id,),
                    )
                    cursor.execute(
                        "delete from equipment_units where id = %s",
                        (unit_id,),
                    )
                if model_id is not None:
                    cursor.execute(
                        "delete from equipment_models_history where model_id = %s",
                        (model_id,),
                    )
                    cursor.execute(
                        "delete from equipment_models where id = %s",
                        (model_id,),
                    )
            connection.commit()


def test_order_happy_path():
    with get_connection() as connection:
        with connection.cursor() as cursor:
            cursor.execute(
                """
                select id from customers
                where client_type = 'INDIVIDUAL'
                  and not blocked_account
                order by id limit 1
                """
            )
            customer_id = cursor.fetchone()[0]

            cursor.execute(
                """
                select eu.id, eu.model_id
                from equipment_units eu
                join equipment_models em on em.id = eu.model_id
                where eu.current_status = 'AVAILABLE'
                  and em.deposit > 200
                order by eu.id limit 1
                """
            )
            unit_id, model_id = cursor.fetchone()
            items = Jsonb([{"model_id": model_id, "quantity": 1}])

            cursor.execute(
                """
                select placeOrder(
                    %s, '2028-10-10 10:00:00', '2028-10-12 10:00:00',
                    'pytest-happy-order', %s
                )
                """,
                (customer_id, items),
            )
            order_id = cursor.fetchone()[0]

            cursor.execute(
                """
                select order_status, rental_cost, required_deposit, pricing_id
                from rental_orders
                where id = %s
                """,
                (order_id,),
            )
            status, rental_cost, required_deposit, pricing_id = cursor.fetchone()
            assert status == "RESERVED"
            assert pricing_id is not None

            cursor.execute(
                "select unit_id from rental_order_items where order_id = %s",
                (order_id,),
            )
            assigned_unit_id = cursor.fetchone()[0]

            advance = round(float(rental_cost) * 0.40, 2)
            cursor.execute(
                """
                select payment_confirmation(
                    %s::int, %s::numeric, 'CARD', 'ADVANCE_PAYMENT', 'pytest-happy-adv'
                )
                """,
                (order_id, advance),
            )
            cursor.execute(
                "select order_status from rental_orders where id = %s",
                (order_id,),
            )
            assert cursor.fetchone()[0] == "CONFIRMED"

            cursor.execute(
                """
                select payment_confirmation(
                    %s::int, %s::numeric, 'CARD', 'DEPOSIT_LOCK', 'pytest-happy-dep-lock'
                )
                """,
                (order_id, required_deposit),
            )

            cursor.execute("select order_status from checkout_order(%s::int)", (order_id,))
            assert cursor.fetchone()[0] == "CHECKED_OUT"

            inspections = Jsonb(
                [
                    {
                        "unit_id": assigned_unit_id,
                        "assessment": "DAMAGED",
                        "fine": 100.00,
                        "notes": {"issue": "scratched housing"},
                    }
                ]
            )
            cursor.execute(
                """
                select reservation_return(
                    %s::int, 'Jan Inspektor', %s::jsonb, '2028-10-12 10:00:00+00'::timestamptz
                )
                """,
                (order_id, inspections),
            )
            total_penalty = float(cursor.fetchone()[0])
            assert total_penalty == 100.00

            remaining_rental = round(float(rental_cost) - advance, 2)
            cursor.execute(
                """
                select payment_confirmation(
                    %s::int, %s::numeric, 'CARD', 'FINAL_PAYMENT', 'pytest-happy-final'
                )
                """,
                (order_id, remaining_rental),
            )

            deposit_refund = round(float(required_deposit) - total_penalty, 2)
            cursor.execute(
                """
                select payment_confirmation(
                    %s::int, %s::numeric, 'CARD', 'DEPOSIT_REFUND', 'pytest-happy-dep-ref'
                )
                """,
                (order_id, deposit_refund),
            )

            cursor.execute("select order_status from close_order(%s::int)", (order_id,))
            assert cursor.fetchone()[0] == "CLOSED"
        connection.rollback()


