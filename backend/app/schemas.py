from datetime import date, datetime
from decimal import Decimal
from typing import Literal, Optional

from pydantic import BaseModel, ConfigDict, EmailStr, Field

PlanType = Literal["veg", "non_veg", "jain", "mixed"]
MealType = Literal["breakfast", "lunch", "dinner"]
DeliveryStatus = Literal["scheduled", "out_for_delivery", "delivered", "missed", "cancelled"]


class ORM(BaseModel):
    model_config = ConfigDict(from_attributes=True)


# ---- auth
class RegisterIn(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    email: EmailStr
    password: str = Field(min_length=6, max_length=128)


class LoginIn(BaseModel):
    email: EmailStr
    password: str


class UserOut(ORM):
    id: int
    name: str
    email: EmailStr
    is_admin: bool = False


class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserOut


# ---- plans
class PlanCreate(BaseModel):
    name: str = Field(min_length=1, max_length=150)
    description: Optional[str] = None
    plan_type: PlanType = "veg"
    meals_per_day: int = Field(1, ge=1, le=3)
    duration_days: int = Field(gt=0, le=366)
    price: Decimal = Field(ge=0, max_digits=10, decimal_places=2)


class PlanUpdate(BaseModel):
    name: Optional[str] = Field(None, min_length=1, max_length=150)
    description: Optional[str] = None
    plan_type: Optional[PlanType] = None
    meals_per_day: Optional[int] = Field(None, ge=1, le=3)
    duration_days: Optional[int] = Field(None, gt=0, le=366)
    price: Optional[Decimal] = Field(None, ge=0, max_digits=10, decimal_places=2)
    is_active: Optional[bool] = None


class PlanOut(ORM):
    id: int
    provider_id: int
    name: str
    description: Optional[str]
    plan_type: str
    meals_per_day: int
    duration_days: int
    price: Decimal
    is_active: bool
    created_at: datetime
    updated_at: datetime


# ---- menu
class MenuCreate(BaseModel):
    plan_id: int
    day_of_week: int = Field(ge=0, le=6)
    meal_type: MealType
    item_name: str = Field(min_length=1, max_length=200)
    description: Optional[str] = None


class MenuUpdate(BaseModel):
    day_of_week: Optional[int] = Field(None, ge=0, le=6)
    meal_type: Optional[MealType] = None
    item_name: Optional[str] = Field(None, min_length=1, max_length=200)
    description: Optional[str] = None


class MenuOut(ORM):
    id: int
    plan_id: int
    day_of_week: int
    meal_type: str
    item_name: str
    description: Optional[str]


# ---- subscriptions
class SubscriptionCreate(BaseModel):
    plan_id: int
    start_date: date
    delivery_address: str = Field(min_length=3)


class CancelIn(BaseModel):
    reason: Optional[str] = None


class RenewIn(BaseModel):
    delivery_address: Optional[str] = Field(None, min_length=3)


class SubscriptionOut(ORM):
    id: int
    plan_id: int
    user_id: int
    status: str
    start_date: date
    end_date: date
    delivery_address: str
    total_amount: Decimal
    paused_at: Optional[datetime]
    cancelled_at: Optional[datetime]
    cancel_reason: Optional[str]
    renewed_from_id: Optional[int]
    created_at: datetime
    plan: PlanOut


# ---- deliveries
class DeliveryCreate(BaseModel):
    delivery_date: date
    meal_type: MealType
    notes: Optional[str] = None


class DeliveryUpdate(BaseModel):
    status: DeliveryStatus
    notes: Optional[str] = None


class DeliveryOut(ORM):
    id: int
    subscription_id: int
    delivery_date: date
    meal_type: str
    status: str
    delivered_at: Optional[datetime]
    notes: Optional[str]
