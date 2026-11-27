from typing import Optional

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..database import get_db
from ..models import TiffinMenuItem, TiffinPlan, User
from ..schemas import MenuCreate, MenuOut, MenuUpdate, PlanCreate, PlanOut, PlanUpdate
from ..security import get_current_user

router = APIRouter(tags=["tiffin"])


def _own_plan(db: Session, plan_id: int, user: User) -> TiffinPlan:
    plan = db.get(TiffinPlan, plan_id)
    if not plan:
        raise HTTPException(404, "Plan not found")
    if plan.provider_id != user.id:
        raise HTTPException(403, "You can only modify your own plans")
    return plan


def _apply(obj, data: dict):
    for k, v in data.items():
        if v is None and k != "description":
            continue
        setattr(obj, k, v)


# ---------------- plans
@router.get("/tiffin/plans", response_model=list[PlanOut])
def list_plans(
    is_active: Optional[bool] = None,
    plan_type: Optional[str] = None,
    mine: bool = False,
    q: Optional[str] = None,
    limit: int = 100,
    offset: int = 0,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    stmt = select(TiffinPlan).order_by(TiffinPlan.id.desc()).limit(min(limit, 200)).offset(offset)
    if is_active is not None:
        stmt = stmt.where(TiffinPlan.is_active == is_active)
    if plan_type:
        stmt = stmt.where(TiffinPlan.plan_type == plan_type)
    if mine:
        stmt = stmt.where(TiffinPlan.provider_id == user.id)
    if q:
        stmt = stmt.where(TiffinPlan.name.ilike(f"%{q}%"))
    return db.scalars(stmt).all()


@router.post("/tiffin/plans", response_model=PlanOut, status_code=201)
def create_plan(body: PlanCreate, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    plan = TiffinPlan(provider_id=user.id, **body.model_dump())
    db.add(plan)
    db.commit()
    db.refresh(plan)
    return plan


@router.get("/tiffin/plans/{plan_id}", response_model=PlanOut)
def get_plan(plan_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    plan = db.get(TiffinPlan, plan_id)
    if not plan:
        raise HTTPException(404, "Plan not found")
    return plan


@router.patch("/tiffin/plans/{plan_id}", response_model=PlanOut)
def update_plan(plan_id: int, body: PlanUpdate, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    plan = _own_plan(db, plan_id, user)
    _apply(plan, body.model_dump(exclude_unset=True))
    db.commit()
    db.refresh(plan)
    return plan


@router.get("/tiffin/plans/{plan_id}/menu", response_model=list[MenuOut])
def plan_menu(plan_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    if not db.get(TiffinPlan, plan_id):
        raise HTTPException(404, "Plan not found")
    stmt = (select(TiffinMenuItem).where(TiffinMenuItem.plan_id == plan_id)
            .order_by(TiffinMenuItem.day_of_week, TiffinMenuItem.meal_type, TiffinMenuItem.id))
    return db.scalars(stmt).all()


@router.patch("/tiffin/plans/{plan_id}/deactivate", response_model=PlanOut)
def deactivate_plan(plan_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    plan = _own_plan(db, plan_id, user)
    plan.is_active = False
    db.commit()
    db.refresh(plan)
    return plan


# ---------------- menu
def _own_item(db: Session, menu_id: int, user: User) -> TiffinMenuItem:
    item = db.get(TiffinMenuItem, menu_id)
    if not item:
        raise HTTPException(404, "Menu item not found")
    _own_plan(db, item.plan_id, user)
    return item


@router.post("/tiffin/menu", response_model=MenuOut, status_code=201)
def create_menu(body: MenuCreate, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    _own_plan(db, body.plan_id, user)
    item = TiffinMenuItem(**body.model_dump())
    db.add(item)
    db.commit()
    db.refresh(item)
    return item


@router.patch("/tiffin/menu/{menu_id}", response_model=MenuOut)
def update_menu(menu_id: int, body: MenuUpdate, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    item = _own_item(db, menu_id, user)
    _apply(item, body.model_dump(exclude_unset=True))
    db.commit()
    db.refresh(item)
    return item


@router.delete("/tiffin/menu/{menu_id}", status_code=204)
def delete_menu(menu_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    item = _own_item(db, menu_id, user)
    db.delete(item)
    db.commit()
