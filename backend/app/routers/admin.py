from typing import Optional

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..database import get_db
from ..models import SubscriptionDelivery, TiffinPlan, TiffinSubscription, User
from ..schemas import PlanOut, PlanUpdate, SubscriptionOut, UserOut
from ..security import require_admin

router = APIRouter(prefix="/admin", tags=["admin"], dependencies=[Depends(require_admin)])


@router.get("/stats")
def stats(db: Session = Depends(get_db)):
    count = lambda m: db.scalar(select(func.count()).select_from(m)) or 0
    by_status = dict(db.execute(
        select(TiffinSubscription.status, func.count()).group_by(TiffinSubscription.status)).all())
    revenue = db.scalar(select(func.coalesce(func.sum(TiffinSubscription.total_amount), 0))
                        .where(TiffinSubscription.status.in_(["active", "paused"]))) or 0
    return {
        "users": count(User),
        "plans": count(TiffinPlan),
        "subscriptions": count(TiffinSubscription),
        "deliveries": count(SubscriptionDelivery),
        "subscriptions_by_status": by_status,
        "active_revenue": float(revenue),
    }


@router.get("/users", response_model=list[UserOut])
def users(db: Session = Depends(get_db)):
    return db.scalars(select(User).order_by(User.id.desc()).limit(500)).all()


@router.get("/plans", response_model=list[PlanOut])
def plans(db: Session = Depends(get_db)):
    return db.scalars(select(TiffinPlan).order_by(TiffinPlan.id.desc()).limit(500)).all()


@router.patch("/plans/{plan_id}", response_model=PlanOut)
def update_plan(plan_id: int, body: PlanUpdate, db: Session = Depends(get_db)):
    plan = db.get(TiffinPlan, plan_id)
    if not plan:
        raise HTTPException(404, "Plan not found")
    for k, v in body.model_dump(exclude_unset=True).items():
        setattr(plan, k, v)
    db.commit()
    db.refresh(plan)
    return plan


@router.get("/subscriptions", response_model=list[SubscriptionOut])
def subscriptions(status: Optional[str] = None, db: Session = Depends(get_db)):
    stmt = select(TiffinSubscription).order_by(TiffinSubscription.id.desc()).limit(500)
    if status:
        stmt = stmt.where(TiffinSubscription.status == status)
    return db.scalars(stmt).all()
