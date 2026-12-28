from fastapi import FastAPI, HTTPException
from psycopg import errors
from psycopg.rows import dict_row
from psycopg.types.json import Jsonb
from src.schemas import BusinessCustomer, IndividualCustomer, PaymentRequest, PlaceOrderRequest, ReturnOrderRequest, UnitCreate, UnitStatusUpdate
from src.dbconnect import get_connection

app = FastAPI(title="GearStore API")
@app.get("/health")
def health_check():
    return {"status": "ok"}

@app.get("/reports/today")
def get_today_report():
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            cursor.execute("select * from rentalAndReturnOrders")
            return cursor.fetchall()

@app.get("/kits/{kit_id}")
def get_current_kit(kit_id: int):
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            cursor.execute("select * from getKitItems(%s::int)", (kit_id,))
            return cursor.fetchall()

@app.get("/reports/overdue")
def get_overdue_report():
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            cursor.execute("select * from afterDeadlineRate")
            return cursor.fetchall()

@app.get("/reports/at-risk")
def get_at_risk_report():
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            cursor.execute("select * from reservedButDestroyed")
            return cursor.fetchall()

@app.get("/reports/revenue")
def get_revenue_report():
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            cursor.execute("select * from revenueReport")
            return cursor.fetchall()


@app.get("/reports/roi")
def get_roi_report():
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            cursor.execute("select * from modelRoiReport")
            return cursor.fetchall()

@app.get("/reports/borrowers")
def get_borrowers_report():
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            cursor.execute("select * from borrowers")
            return cursor.fetchall()


@app.get("/units/available")
def get_available_units(start: str, end: str):
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            cursor.execute(
                "select * from getavailableunits(%s::timestamp, %s::timestamp)",
                (start, end),
            )
            return cursor.fetchall()

@app.get("/reports/calendar")
def get_calendar_report(start: str, end: str):
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            cursor.execute(
                "select * from generatecalendar(%s::date, %s::date)",
                (start, end),
            )
            return cursor.fetchall()


@app.get("/units/{unit_id}/history")
def get_unit_history(unit_id: int, date: str):
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            cursor.execute(
                "select * from archivedinspections(%s::int, %s::timestamptz)",
                (unit_id, date),
            )
            return cursor.fetchall()


@app.get("/orders/{order_id}")
def get_order(order_id: int):
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            cursor.execute("select * from rental_orders where id = %s", (order_id,))
            order = cursor.fetchone()
            if order is None:
                raise HTTPException(status_code=404, detail="Order not found")
            cursor.execute(
                """
                select id, order_id, unit_id, kit_id, reservation_start, reservation_end,
                       daily_wage, buffer_hours, allocation_status,
                       blocked_period::text as blocked_period
                from rental_order_items
                where order_id = %s
                order by id
                """,
                (order_id,),
            )
            order["items"] = cursor.fetchall()
            cursor.execute(
                """
                select id, order_id, technician_id, category_id,
                       duty_period::text as duty_period, hourly_wage, booking_status
                from order_technicians
                where order_id = %s
                order by id
                """,
                (order_id,),
            )
            order["technicians"] = cursor.fetchall()
            cursor.execute(
                "select * from operations_history where order_id = %s order by operation_date, id",
                (order_id,),
            )
            order["operations"] = cursor.fetchall()
            cursor.execute(
                "select * from inspections where order_id = %s order by inspection_date, id",
                (order_id,),
            )
            order["inspections"] = cursor.fetchall()
            return order



@app.post("/units", status_code=201)
def create_unit(unit: UnitCreate):
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            try:
                cursor.execute(
                    """
                    insert into equipment_units (
                        model_id, serial_number, inventory_code,
                        location, purchase_date, current_status
                    )
                    values (%s, %s, %s, %s, %s, %s)
                    returning *
                    """,
                    (
                        unit.model_id,
                        unit.serial_number,
                        unit.inventory_code,
                        unit.location,
                        unit.purchase_date,
                        unit.current_status,
                    ),
                )
                connection.commit()
                return cursor.fetchone()
            except errors.UniqueViolation as error:
                connection.rollback()
                raise HTTPException(status_code=409, detail=error.diag.message_primary)
            except (errors.CheckViolation, errors.ForeignKeyViolation) as error:
                connection.rollback()
                raise HTTPException(status_code=400, detail=error.diag.message_primary)

@app.patch("/units/{unit_id}/status", status_code=200)
def update_unit_status(unit_id: int, status: UnitStatusUpdate):
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            try:
                cursor.execute(
                    """
                    update equipment_units
                    set current_status = %s
                    where id = %s
                    returning *
                    """,
                    (status.status, unit_id),
                )
                updated_unit = cursor.fetchone()
                if updated_unit is None:
                    connection.rollback()
                    raise HTTPException(status_code=404, detail="Unit not found")
                connection.commit()
                return updated_unit
            except errors.CheckViolation as error:
                connection.rollback()
                raise HTTPException(status_code=400, detail=error.diag.message_primary)



@app.delete("/technicians/{technician_id}/certifications/{category_id}")
def remove_certification(technician_id: int, category_id: int):
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            cursor.execute(
                """
                delete from technician_certifications
                where technician_id = %s and category_id = %s
                returning *
                """,
                (technician_id, category_id),
            )
            removed_certification = cursor.fetchone()
            if removed_certification is None:
                connection.rollback()
                raise HTTPException(status_code=404, detail="Certification not found")
            connection.commit()
            return removed_certification

@app.post("/customers/individual", status_code=201)
def create_individual_customer(customer: IndividualCustomer):
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            try:
                cursor.execute(
                    """
                    insert into customers (
                        client_type, phone_number, email_address, discount_rate
                    )
                    values ('INDIVIDUAL', %s, %s, %s)
                    returning id
                    """,
                    (customer.phone_number, customer.email_address, customer.discount_rate),
                )
                customer_id = cursor.fetchone()["id"]
                cursor.execute(
                    """
                    insert into individual_customers (
                        clients_id, first_name, middle_name, last_name, document_series
                    )
                    values (%s, %s, %s, %s, %s)
                    returning *
                    """,
                    (
                        customer_id,
                        customer.first_name,
                        customer.middle_name,
                        customer.last_name,
                        customer.document_series,
                    ),
                )
                details = cursor.fetchone()
                connection.commit()
                return {"customer_id": customer_id, **details}
            except errors.UniqueViolation as error:
                connection.rollback()
                raise HTTPException(status_code=409, detail=error.diag.message_primary)
            except errors.CheckViolation as error:
                connection.rollback()
                raise HTTPException(status_code=400, detail=error.diag.message_primary)


@app.post("/customers/business", status_code=201)
def create_business_customer(customer: BusinessCustomer):
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            try:
                cursor.execute(
                    """
                    insert into customers (
                        client_type, phone_number, email_address, discount_rate
                    )
                    values ('BUSINESS', %s, %s, %s)
                    returning id
                    """,
                    (customer.phone_number, customer.email_address, customer.discount_rate),
                )
                customer_id = cursor.fetchone()["id"]
                cursor.execute(
                    """
                    insert into business_customers (
                        customer_id, company_name, nip_number,
                        company_address, credit_limit, deferred_payment_days
                    )
                    values (%s, %s, %s, %s, %s, %s)
                    returning *
                    """,
                    (
                        customer_id,
                        customer.company_name,
                        customer.nip_number,
                        customer.company_address,
                        customer.credit_limit,
                        customer.deferred_payment_days,
                    ),
                )
                details = cursor.fetchone()
                connection.commit()
                return {"customer_id": customer_id, **details}
            except errors.UniqueViolation as error:
                connection.rollback()
                raise HTTPException(status_code=409, detail=error.diag.message_primary)
            except errors.CheckViolation as error:
                connection.rollback()
                raise HTTPException(status_code=400, detail=error.diag.message_primary)



@app.post("/orders", status_code=201)
def place_order(order_request: PlaceOrderRequest):
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            try:
                items_json = Jsonb([item.model_dump() for item in order_request.items])
                technicians_json = Jsonb([tech.model_dump() for tech in order_request.technicians])
                cursor.execute(
                    """
                    select placeOrder(
                        %s::int, %s::timestamp, %s::timestamp,
                        %s::text, %s::jsonb, %s::jsonb
                    ) as order_id
                    """,
                    (
                        order_request.customer_id,
                        order_request.start,
                        order_request.end,
                        order_request.idempotency_key,
                        items_json,
                        technicians_json,
                    ),
                )
                result = cursor.fetchone()
                connection.commit()
                return result
            except (errors.ExclusionViolation, errors.UniqueViolation) as error:
                connection.rollback()
                raise HTTPException(status_code=409, detail=error.diag.message_primary)
            except (errors.RaiseException, errors.CheckViolation, errors.ForeignKeyViolation) as error:
                connection.rollback()
                raise HTTPException(status_code=400, detail=error.diag.message_primary)


@app.post("/orders/{order_id}/payments", status_code=201)
def confirm_payment(order_id: int, payment: PaymentRequest):
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            try:
                cursor.execute(
                    """
                    select payment_confirmation(
                        %s::int, %s::numeric, %s::text, %s::text, %s::text
                    ) as payment_id
                    """,
                    (
                        order_id,
                        payment.amount,
                        payment.payment_method,
                        payment.operation_type,
                        payment.idempotency_key,
                    ),
                )
                result = cursor.fetchone()
                connection.commit()
                return result
            except errors.UniqueViolation as error:
                connection.rollback()
                raise HTTPException(status_code=409, detail=error.diag.message_primary)
            except (errors.RaiseException, errors.CheckViolation) as error:
                connection.rollback()
                raise HTTPException(status_code=400, detail=error.diag.message_primary)


@app.post("/orders/expire")
def expire_orders():
    with get_connection() as connection:
        with connection.cursor() as cursor:
            cursor.execute("call cancel_expired_orders()")
            connection.commit()
            return {"status": "ok"}


@app.post("/orders/{order_id}/checkout")
def checkout_order(order_id: int):
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            try:
                cursor.execute(
                    "select order_status from rental_orders where id = %s for update",
                    (order_id,),
                )
                if cursor.fetchone() is None:
                    connection.rollback()
                    raise HTTPException(status_code=404, detail="Order not found")
                cursor.execute(
                    """
                    update rental_orders
                    set order_status = 'CHECKED_OUT',
                        actual_start = coalesce(actual_start, now())
                    where id = %s
                    returning *
                    """,
                    (order_id,),
                )
                updated_order = cursor.fetchone()
                cursor.execute(
                    """
                    update rental_order_items
                    set allocation_status = 'CHECKED_OUT'
                    where order_id = %s and allocation_status = 'RESERVED'
                    """,
                    (order_id,),
                )
                cursor.execute(
                    """
                    update order_technicians
                    set booking_status = 'CONFIRMED'
                    where order_id = %s and booking_status = 'RESERVED'
                    """,
                    (order_id,),
                )
                connection.commit()
                return updated_order
            except errors.RaiseException as error:
                connection.rollback()
                raise HTTPException(status_code=400, detail=error.diag.message_primary)


@app.post("/orders/{order_id}/cancel")
def cancel_order(order_id: int):
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            try:
                cursor.execute(
                    "select order_status from rental_orders where id = %s for update",
                    (order_id,),
                )
                if cursor.fetchone() is None:
                    connection.rollback()
                    raise HTTPException(status_code=404, detail="Order not found")
                cursor.execute(
                    """
                    update rental_orders
                    set order_status = 'CANCELLED'
                    where id = %s
                    returning *
                    """,
                    (order_id,),
                )
                updated_order = cursor.fetchone()
                cursor.execute(
                    """
                    update rental_order_items
                    set allocation_status = 'CANCELLED'
                    where order_id = %s and allocation_status = 'RESERVED'
                    """,
                    (order_id,),
                )
                cursor.execute(
                    """
                    update order_technicians
                    set booking_status = 'CANCELLED'
                    where order_id = %s and booking_status in ('RESERVED', 'CONFIRMED')
                    """,
                    (order_id,),
                )
                connection.commit()
                return updated_order
            except errors.RaiseException as error:
                connection.rollback()
                raise HTTPException(status_code=400, detail=error.diag.message_primary)


@app.post("/orders/{order_id}/close")
def close_order(order_id: int):
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            try:
                cursor.execute(
                    "select order_status from rental_orders where id = %s for update",
                    (order_id,),
                )
                if cursor.fetchone() is None:
                    connection.rollback()
                    raise HTTPException(status_code=404, detail="Order not found")
                cursor.execute(
                    """
                    update rental_orders
                    set order_status = 'CLOSED'
                    where id = %s
                    returning *
                    """,
                    (order_id,),
                )
                updated_order = cursor.fetchone()
                connection.commit()
                return updated_order
            except errors.RaiseException as error:
                connection.rollback()
                raise HTTPException(status_code=400, detail=error.diag.message_primary)



@app.post("/orders/{order_id}/return")
def return_order(order_id: int, return_request: ReturnOrderRequest):
    with get_connection() as connection:
        with connection.cursor(row_factory=dict_row) as cursor:
            try:
                inspections_json = Jsonb(
                    [inspection.model_dump() for inspection in return_request.inspections]
                )
                if return_request.return_date is not None:
                    cursor.execute(
                        "select reservation_return(%s::int, %s::text, %s::jsonb, %s::timestamptz) as total_penalty",
                        (order_id, return_request.inspector_name, inspections_json, return_request.return_date),
                    )
                else:
                    cursor.execute(
                        "select reservation_return(%s::int, %s::text, %s::jsonb) as total_penalty",
                        (order_id, return_request.inspector_name, inspections_json),
                    )
                result = cursor.fetchone()
                connection.commit()
                return result
            except (errors.RaiseException, errors.CheckViolation) as error:
                connection.rollback()
                raise HTTPException(status_code=400, detail=error.diag.message_primary)
