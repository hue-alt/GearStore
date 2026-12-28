from datetime import date, datetime
from pydantic import BaseModel


class UnitStatusUpdate(BaseModel):
    status: str


class UnitCreate(BaseModel):
    model_id: int
    serial_number: str
    inventory_code: str
    location: str
    purchase_date: date
    current_status: str = "AVAILABLE"


class IndividualCustomer(BaseModel):
    phone_number: str
    email_address: str
    discount_rate: float = 0.0
    first_name: str
    middle_name: str | None = None
    last_name: str
    document_series: str


class BusinessCustomer(BaseModel):
    phone_number: str
    email_address: str
    discount_rate: float = 0.0
    company_name: str
    nip_number: str
    company_address: str
    credit_limit: float
    deferred_payment_days: int = 0


class OrderItem(BaseModel):
    model_id: int | None = None
    kit_id: int | None = None
    quantity: int


class OrderTechnician(BaseModel):
    technician_id: int
    category_id: int


class PlaceOrderRequest(BaseModel):
    customer_id: int
    start: datetime
    end: datetime
    idempotency_key: str
    items: list[OrderItem]
    technicians: list[OrderTechnician] = []


class PaymentRequest(BaseModel):
    amount: float
    payment_method: str
    operation_type: str
    idempotency_key: str


class ReturnInspection(BaseModel):
    unit_id: int
    assessment: str = "OK"
    fine: float = 0.0
    notes: dict | None = None


class ReturnOrderRequest(BaseModel):
    inspector_name: str
    inspections: list[ReturnInspection] = []
    return_date: datetime | None = None
