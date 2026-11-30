"""Fill an empty database with demo data so a freshly deployed site is not blank.

Usage (set DATABASE_URL and JWT_SECRET first, run migrate.py before this):
    SEED_PASSWORD=<password for the demo accounts> python seed_demo.py

Creates (skipping anything that already exists):
  - admin@demo.com   (make this email admin by setting ADMIN_EMAILS=admin@demo.com on the backend)
  - customer@demo.com
  - 3 plans owned by the admin, each with a Monday-Friday lunch menu
"""
import os
import sys

from sqlalchemy import select

from app import models
from app.database import SessionLocal
from app.security import hash_password

password = os.environ.get("SEED_PASSWORD")
if not password or len(password) < 6:
    sys.exit("Set SEED_PASSWORD (min 6 characters) in the environment.")

PLANS = [
    ("Home Thali", "Roti, sabzi, dal, rice", "veg", 2, 30, "3200.00",
     ["Dal Tadka + 3 Roti", "Paneer Butter Masala + Rice", "Rajma + Jeera Rice", "Mix Veg + 3 Roti", "Chole + Rice"]),
    ("Protein Box", "High-protein lunch", "non_veg", 1, 14, "1800.00",
     ["Grilled Chicken + Rice", "Egg Curry + 3 Roti", "Fish Curry + Rice", "Chicken Tikka + Salad", "Egg Bhurji + 3 Roti"]),
    ("Jain Lunch", "No onion, no garlic", "jain", 1, 7, "700.00",
     ["Lauki Sabzi + 3 Roti", "Moong Dal + Rice", "Besan Gatta + Roti", "Dal Khichdi", "Tinda Masala + 3 Roti"]),
]

with SessionLocal() as db:
    def user(name, email):
        u = db.scalar(select(models.User).where(models.User.email == email))
        if not u:
            u = models.User(name=name, email=email, password_hash=hash_password(password))
            db.add(u)
            db.commit()
            print("created user", email)
        return u

    admin = user("Demo Admin", "admin@demo.com")
    user("Demo Customer", "customer@demo.com")

    for name, desc, ptype, meals, days, price, lunches in PLANS:
        if db.scalar(select(models.TiffinPlan).where(models.TiffinPlan.name == name)):
            continue
        plan = models.TiffinPlan(provider_id=admin.id, name=name, description=desc, plan_type=ptype,
                                 meals_per_day=meals, duration_days=days, price=price)
        db.add(plan)
        db.flush()
        for day, item in enumerate(lunches):
            db.add(models.TiffinMenuItem(plan_id=plan.id, day_of_week=day, meal_type="lunch", item_name=item))
        db.commit()
        print("created plan", name)

print("done")
