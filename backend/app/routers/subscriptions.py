from datetime import datetime, timedelta, timezone
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from ..database import get_db
from ..models import SubscriptionDelivery, TiffinPlan, TiffinSubscription, User
from ..schemas import (CancelIn, DeliveryCreate, DeliveryOut, DeliveryUpdate, RenewIn,
                       SubscriptionCreate, SubscriptionOut)
from ..security import get_current_user

router = APIRouter(prefix="/subscriptions", tags=["subscriptions"])


def _now():
    return datetime.now(timezone.utc)


def _get_sub(db: Session, sub_id: int, user: User) -> TiffinSubscription:
    sub = db.get(TiffinSubscription, sub_id)
    if not sub:
        raise HTTPException(404, "Subscription not found")
    if not user.is_admin and user.id not in (sub.user_id, sub.plan.provider_id):
        raise HTTPException(403, "Not allowed")
    return sub


def _require(sub: TiffinSubscription, *allowed: str):
    if sub.status not in allowed:
        raise HTTPException(409, f"Subscription is '{sub.status}'; allowed only when: {', '.join(allowed)}")


def _save(db: Session, sub: TiffinSubscription):
    db.commit()
    db.refresh(sub)
    return sub


@router.get("/", response_model=list[SubscriptionOut])
def list_subs(status: Optional[str] = None, limit: int = 100, offset: int = 0,
              db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    stmt = (select(TiffinSubscription).join(TiffinPlan, TiffinSubscription.plan_id == TiffinPlan.id)
            .where(or_(TiffinSubscription.user_id == user.id, TiffinPlan.provider_id == user.id))
            .order_by(TiffinSubscription.id.desc()).limit(min(limit, 200)).offset(offset))
    if status:
        stmt = stmt.where(TiffinSubscription.status == status)
    return db.scalars(stmt).all()


@router.post("/", response_model=SubscriptionOut, status_code=201)
def create_sub(body: SubscriptionCreate, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    plan = db.get(TiffinPlan, body.plan_id)
    if not plan:
        raise HTTPException(404, "Plan not found")
    if not plan.is_active:
        raise HTTPException(409, "Plan is not active")
    if body.start_date < _now().date():
        raise HTTPException(422, "start_date cannot be in the past")
    sub = TiffinSubscription(
        plan_id=plan.id, user_id=user.id, status="pending", start_date=body.start_date,
        end_date=body.start_date + timedelta(days=plan.duration_days - 1),
        delivery_address=body.delivery_address, total_amount=plan.price)
    db.add(sub)
    db.commit()
    db.refresh(sub)
    return sub


@router.get("/{subscription_id}", response_model=SubscriptionOut)
def get_sub(subscription_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return _get_sub(db, subscription_id, user)


@router.patch("/{subscription_id}/confirm", response_model=SubscriptionOut)
def confirm(subscription_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    sub = _get_sub(db, subscription_id, user)
    _require(sub, "pending")
    sub.status = "active"
    return _save(db, sub)


@router.patch("/{subscription_id}/cancel", response_model=SubscriptionOut)
def cancel(subscription_id: int, body: CancelIn | None = None, db: Session = Depends(get_db),
           user: User = Depends(get_current_user)):
    sub = _get_sub(db, subscription_id, user)
    _require(sub, "pending", "active", "paused")
    sub.status = "cancelled"
    sub.cancelled_at = _now()
    sub.cancel_reason = body.reason if body else None
    for d in db.scalars(select(SubscriptionDelivery).where(
            SubscriptionDelivery.subscription_id == sub.id, SubscriptionDelivery.status == "scheduled")):
        d.status = "cancelled"
    return _save(db, sub)


@router.patch("/{subscription_id}/pause", response_model=SubscriptionOut)
def pause(subscription_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    sub = _get_sub(db, subscription_id, user)
    _require(sub, "active")
    sub.status = "paused"
    sub.paused_at = _now()
    return _save(db, sub)


@router.patch("/{subscription_id}/resume", response_model=SubscriptionOut)
def resume(subscription_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    sub = _get_sub(db, subscription_id, user)
    _require(sub, "paused")
    # extend the end date by the number of days the subscription was paused
    paused_days = max((_now().date() - sub.paused_at.date()).days, 0)
    sub.end_date = sub.end_date + timedelta(days=paused_days)
    sub.status = "active"
    sub.paused_at = None
    return _save(db, sub)


@router.post("/{subscription_id}/renew", response_model=SubscriptionOut, status_code=201)
def renew(subscription_id: int, body: RenewIn | None = None, db: Session = Depends(get_db),
          user: User = Depends(get_current_user)):
    old = _get_sub(db, subscription_id, user)
    if old.user_id != user.id:
        raise HTTPException(403, "Only the subscriber can renew")
    _require(old, "active", "expired", "paused")
    plan = old.plan
    if not plan.is_active:
        raise HTTPException(409, "Plan is no longer active")
    start = max(old.end_date + timedelta(days=1), _now().date())
    new = TiffinSubscription(
        plan_id=plan.id, user_id=user.id, status="pending", start_date=start,
        end_date=start + timedelta(days=plan.duration_days - 1),
        delivery_address=(body.delivery_address if body and body.delivery_address else old.delivery_address),
        total_amount=plan.price, renewed_from_id=old.id)
    db.add(new)
    db.commit()
    db.refresh(new)
    return new


# ---------------- deliveries
@router.get("/{subscription_id}/deliveries", response_model=list[DeliveryOut])
def list_deliveries(subscription_id: int, status: Optional[str] = None, db: Session = Depends(get_db),
                    user: User = Depends(get_current_user)):
    _get_sub(db, subscription_id, user)
    stmt = (select(SubscriptionDelivery).where(SubscriptionDelivery.subscription_id == subscription_id)
            .order_by(SubscriptionDelivery.delivery_date, SubscriptionDelivery.id))
    if status:
        stmt = stmt.where(SubscriptionDelivery.status == status)
    return db.scalars(stmt).all()


@router.post("/{subscription_id}/deliveries", response_model=DeliveryOut, status_code=201)
def schedule_delivery(subscription_id: int, body: DeliveryCreate, db: Session = Depends(get_db),
                      user: User = Depends(get_current_user)):
    sub = _get_sub(db, subscription_id, user)
    _require(sub, "active")
    if not (sub.start_date <= body.delivery_date <= sub.end_date):
        raise HTTPException(422, f"delivery_date must be between {sub.start_date} and {sub.end_date}")
    d = SubscriptionDelivery(subscription_id=sub.id, **body.model_dump())
    db.add(d)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(409, "A delivery for this date and meal is already scheduled")
    db.refresh(d)
    return d


@router.patch("/{subscription_id}/deliveries/{delivery_id}", response_model=DeliveryOut)
def update_delivery(subscription_id: int, delivery_id: int, body: DeliveryUpdate,
                    db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    sub = _get_sub(db, subscription_id, user)
    d = db.get(SubscriptionDelivery, delivery_id)
    if not d or d.subscription_id != sub.id:
        raise HTTPException(404, "Delivery not found")
    d.status = body.status
    if body.notes is not None:
        d.notes = body.notes
    d.delivered_at = _now() if body.status == "delivered" else None
    db.commit()
    db.refresh(d)
    return d
