"""Run an isolated, loopback-only API for Android and Swagger demos."""
import argparse
import json
import os
import secrets
from pathlib import Path

import uvicorn
from sqlalchemy import create_engine, event, select
from sqlalchemy.engine import URL
from sqlalchemy.orm import Session

ROOT = Path(__file__).resolve().parent


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=8000)
    args = parser.parse_args()
    data_dir = ROOT / ".venv"
    data_dir.mkdir(exist_ok=True)
    accounts_file = data_dir / "demo-accounts.json"
    if accounts_file.exists():
        accounts = json.loads(accounts_file.read_text(encoding="utf-8"))
    else:
        accounts = {
            "admin_email": "demo-admin@example.com",
            "admin_password": secrets.token_urlsafe(24),
            "user_email": "demo-user@example.com",
            "user_password": secrets.token_urlsafe(24),
        }
        accounts_file.write_text(json.dumps(accounts, indent=2), encoding="utf-8")

    os.environ["SECRET_KEY"] = secrets.token_urlsafe(48)
    os.environ["DEBUG"] = "false"
    from app.core.database import Base, get_db
    from app.core.security import get_password_hash
    from app.main import app
    from app.models import Artwork, Category, User

    engine = create_engine(
        URL.create("sqlite", database=str(data_dir / "atelier-demo.sqlite3"))
    )

    @event.listens_for(engine, "connect")
    def enable_foreign_keys(connection, _record):
        connection.execute("PRAGMA foreign_keys=ON")

    Base.metadata.create_all(engine)
    with Session(engine) as db:
        for role in ("admin", "user"):
            email = accounts[f"{role}_email"]
            if db.scalar(select(User).where(User.email == email)) is None:
                db.add(User(
                    email=email,
                    full_name=f"Demo {role}",
                    password_hash=get_password_hash(accounts[f"{role}_password"]),
                    role=role,
                ))
        category = db.scalar(select(Category).where(Category.name == "Renaissance"))
        if category is None:
            category = Category(name="Renaissance")
            db.add(category)
            db.flush()
            db.add(Artwork(
                title="Mona Lisa",
                artist="Leonardo da Vinci",
                year=1503,
                image_url="https://upload.wikimedia.org/wikipedia/commons/thumb/6/6a/Mona_Lisa.jpg/500px-Mona_Lisa.jpg",
                category_id=category.id,
            ))
        db.commit()

    def demo_db():
        with Session(engine) as db:
            yield db

    app.dependency_overrides[get_db] = demo_db
    print(f"Demo accounts: {accounts_file}", flush=True)
    uvicorn.run(app, host="127.0.0.1", port=args.port)


if __name__ == "__main__":
    main()
