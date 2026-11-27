"""Apply every SQL file in migrations/ in order.  Usage: python migrate.py"""
import pathlib

from app.database import engine

for f in sorted(pathlib.Path(__file__).parent.joinpath("migrations").glob("*.sql")):
    with engine.begin() as c:
        c.exec_driver_sql(f.read_text(encoding="utf-8"))
    print("applied", f.name)
