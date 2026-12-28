from fastapi.testclient import TestClient
from src.api import app
from src.dbconnect import get_connection

client = TestClient(app)


def test_health():
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


def test_reports():
    paths = [
        "/reports/today",
        "/kits/16",
        "/reports/overdue",
        "/reports/at-risk",
        "/reports/revenue",
        "/reports/roi",
        "/reports/borrowers",
        "/units/available?start=2028-09-01T10:00:00&end=2028-09-03T10:00:00",
        "/reports/calendar?start=2026-01-01&end=2026-01-31",
        "/units/1/history?date=2026-06-01T00:00:00Z",
    ]
    for path in paths:
        response = client.get(path)
        assert response.status_code == 200, path
        assert isinstance(response.json(), list)


def test_order_not_found():
    response = client.get("/orders/999999")
    assert response.status_code == 404
    assert response.json() == {"detail": "Order not found"}


def test_order_validation():
    response = client.post("/orders", json={"customer_id": 1})
    assert response.status_code == 422


def test_units():
    unit_id = None
    payload = {
        "model_id": 1,
        "serial_number": "API-SN-999",
        "inventory_code": "API-INV-999",
        "location": "Warsaw",
        "purchase_date": "2026-01-10",
    }
    try:
        created = client.post("/units", json=payload)
        assert created.status_code == 201
        unit_id = created.json()["id"]

        duplicate_payload = {**payload, "inventory_code": "API-INV-1000"}
        duplicate = client.post("/units", json=duplicate_payload)
        assert duplicate.status_code == 409

        bad_payload = {
            **payload,
            "serial_number": "API-SN-BAD",
            "inventory_code": "API-INV-BAD",
            "current_status": "BOGUS",
        }
        bad_unit = client.post("/units", json=bad_payload)
        assert bad_unit.status_code == 400

        updated = client.patch(
            f"/units/{unit_id}/status",
            json={"status": "MAINTENANCE"},
        )
        assert updated.status_code == 200

        bad_status = client.patch(
            f"/units/{unit_id}/status",
            json={"status": "BOGUS"},
        )
        assert bad_status.status_code == 400

        missing = client.patch(
            "/units/999999/status",
            json={"status": "AVAILABLE"},
        )
        assert missing.status_code == 404
    finally:
        if unit_id is not None:
            with get_connection() as connection:
                with connection.cursor() as cursor:
                    cursor.execute(
                        "delete from equipment_units_history where unit_id = %s",
                        (unit_id,),
                    )
                    cursor.execute(
                        "delete from equipment_units where id = %s",
                        (unit_id,),
                    )
                connection.commit()


def test_remove_cert():
    with get_connection() as connection:
        with connection.cursor() as cursor:
            cursor.execute(
                """
                select technician_id, category_id,
                       obtaining_certificate_date, certificate_valid_date
                from technician_certifications
                limit 1
                """
            )
            tech_id, cat_id, obtained, valid = cursor.fetchone()

    url = f"/technicians/{tech_id}/certifications/{cat_id}"
    try:
        removed = client.delete(url)
        assert removed.status_code == 200

        missing = client.delete(url)
        assert missing.status_code == 404
    finally:
        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(
                    """
                    insert into technician_certifications (
                        technician_id, category_id,
                        obtaining_certificate_date, certificate_valid_date
                    )
                    values (%s, %s, %s, %s)
                    on conflict do nothing
                    """,
                    (tech_id, cat_id, obtained, valid),
                )
            connection.commit()


def test_customers():
    created_ids = []
    individual = {
        "phone_number": "999888777",
        "email_address": "jan.api@example.com",
        "discount_rate": 5.0,
        "first_name": "Jan",
        "last_name": "Kowalski",
        "document_series": "IND999888",
    }
    business = {
        "phone_number": "888777666",
        "email_address": "biz.api@example.com",
        "company_name": "API Film Sp. z o.o.",
        "nip_number": "9998887766",
        "company_address": "ul. Filmowa 1",
        "credit_limit": 10000.0,
        "deferred_payment_days": 14,
    }
    try:
        ind_created = client.post("/customers/individual", json=individual)
        assert ind_created.status_code == 201
        created_ids.append(ind_created.json()["customer_id"])

        ind_dup = client.post("/customers/individual", json=individual)
        assert ind_dup.status_code == 409

        bad_individual = {
            **individual,
            "phone_number": "999888776",
            "email_address": "bad.ind@example.com",
            "document_series": "IND999887",
            "discount_rate": 200.0,
        }
        ind_bad = client.post("/customers/individual", json=bad_individual)
        assert ind_bad.status_code == 400

        biz_created = client.post("/customers/business", json=business)
        assert biz_created.status_code == 201
        created_ids.append(biz_created.json()["customer_id"])

        biz_dup = client.post("/customers/business", json=business)
        assert biz_dup.status_code == 409

        bad_business = {
            **business,
            "phone_number": "888777665",
            "email_address": "bad.biz@example.com",
            "nip_number": "9998887765",
            "credit_limit": -50.0,
        }
        biz_bad = client.post("/customers/business", json=bad_business)
        assert biz_bad.status_code == 400
    finally:
        if created_ids:
            with get_connection() as connection:
                with connection.cursor() as cursor:
                    cursor.execute(
                        "delete from individual_customers where clients_id = any(%s)",
                        (created_ids,),
                    )
                    cursor.execute(
                        "delete from business_customers where customer_id = any(%s)",
                        (created_ids,),
                    )
                    cursor.execute(
                        "delete from customers where id = any(%s)",
                        (created_ids,),
                    )
                connection.commit()


def test_orders_and_lifecycle():
    customer_id = None
    order_ids = []
    try:
        customer = client.post(
            "/customers/individual",
            json={
                "phone_number": "700800900",
                "email_address": "orders.api@example.com",
                "first_name": "Anna",
                "last_name": "Testowa",
                "document_series": "ORD123456",
            },
        )
        assert customer.status_code == 201
        customer_id = customer.json()["customer_id"]

        with get_connection() as connection:
            with connection.cursor() as cursor:
                cursor.execute(
                    """
                    select tc.technician_id, tc.category_id
                    from technician_certifications tc
                    join technicians t on t.id = tc.technician_id
                    where t.is_active
                      and tc.obtaining_certificate_date <= '2029-05-01'
                      and (
                          tc.certificate_valid_date is null
                          or tc.certificate_valid_date >= '2029-05-05'
                      )
                    limit 1
                    """
                )
                tech_id, cat_id = cursor.fetchone()

        slot = {
            "customer_id": customer_id,
            "start": "2029-05-01T10:00:00",
            "end": "2029-05-03T10:00:00",
            "items": [{"model_id": 1, "quantity": 1}],
            "technicians": [{"technician_id": tech_id, "category_id": cat_id}],
        }

        first = client.post("/orders", json={**slot, "idempotency_key": "api-test-1"})
        assert first.status_code == 201
        first_id = first.json()["order_id"]
        order_ids.append(first_id)

        repeated = client.post("/orders", json={**slot, "idempotency_key": "api-test-1"})
        assert repeated.status_code == 201
        assert repeated.json()["order_id"] == first_id

        empty_payload = {**slot, "idempotency_key": "api-test-empty", "items": []}
        empty_order = client.post("/orders", json=empty_payload)
        assert empty_order.status_code == 400

        detail = client.get(f"/orders/{first_id}")
        assert detail.status_code == 200
        data = detail.json()
        assert data["order_status"] == "RESERVED"
        assert isinstance(data["items"][0]["blocked_period"], str)
        assert isinstance(data["technicians"][0]["duty_period"], str)

        assert client.post(f"/orders/{first_id}/checkout").status_code == 400
        assert client.post(f"/orders/{first_id}/close").status_code == 400

        bad_return = client.post(
            f"/orders/{first_id}/return",
            json={"inspector_name": "Jan"},
        )
        assert bad_return.status_code == 400

        bad_payment = client.post(
            f"/orders/{first_id}/payments",
            json={
                "amount": -10,
                "payment_method": "CARD",
                "operation_type": "ADVANCE_PAYMENT",
                "idempotency_key": "api-test-bad-pay",
            },
        )
        assert bad_payment.status_code == 400

        cancelled = client.post(f"/orders/{first_id}/cancel")
        assert cancelled.status_code == 200
        assert cancelled.json()["order_status"] == "CANCELLED"

        rebooked = client.post("/orders", json={**slot, "idempotency_key": "api-test-2"})
        assert rebooked.status_code == 201
        order_ids.append(rebooked.json()["order_id"])

        for action in ("checkout", "cancel", "close"):
            response = client.post(f"/orders/999999/{action}")
            assert response.status_code == 404
    finally:
        with get_connection() as connection:
            with connection.cursor() as cursor:
                if order_ids:
                    cursor.execute(
                        "delete from order_technicians where order_id = any(%s)",
                        (order_ids,),
                    )
                    cursor.execute(
                        "delete from rental_order_items where order_id = any(%s)",
                        (order_ids,),
                    )
                    cursor.execute(
                        "delete from rental_orders where id = any(%s)",
                        (order_ids,),
                    )
                if customer_id is not None:
                    cursor.execute(
                        "delete from individual_customers where clients_id = %s",
                        (customer_id,),
                    )
                    cursor.execute(
                        "delete from customers where id = %s",
                        (customer_id,),
                    )
            connection.commit()
