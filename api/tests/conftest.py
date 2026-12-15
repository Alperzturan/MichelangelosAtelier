import sys
from pathlib import Path
from typing import Dict, Generator

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, event
from sqlalchemy.orm import Session, sessionmaker
from sqlalchemy.pool import StaticPool

API_ROOT = Path(__file__).resolve().parent.parent
if str(API_ROOT) not in sys.path:
    sys.path.insert(0, str(API_ROOT))

from app.core.database import Base, get_db  # noqa: E402
from app.core.security import create_access_token, get_password_hash  # noqa: E402
from app.main import app  # noqa: E402
from app.models import Artwork, Category, User  # noqa: E402


SQLALCHEMY_TEST_DATABASE_URL = "sqlite://"

engine = create_engine(
    SQLALCHEMY_TEST_DATABASE_URL,
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)


@event.listens_for(engine, "connect")
def _enable_sqlite_foreign_keys(dbapi_connection, _connection_record):
    cursor = dbapi_connection.cursor()
    cursor.execute("PRAGMA foreign_keys=ON")
    cursor.close()


TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)


@pytest.fixture()
def db_session() -> Generator[Session, None, None]:
    Base.metadata.create_all(bind=engine)
    session = TestingSessionLocal()
    try:
        yield session
    finally:
        session.close()
        Base.metadata.drop_all(bind=engine)


@pytest.fixture()
def client(db_session: Session) -> Generator[TestClient, None, None]:
    def override_get_db():
        try:
            yield db_session
        finally:
            pass

    app.dependency_overrides[get_db] = override_get_db
    with TestClient(app) as test_client:
        yield test_client
    app.dependency_overrides.clear()


@pytest.fixture()
def sample_category(db_session: Session) -> Category:
    category = Category(name="Rönesans", description="14-16. yüzyıl Avrupa sanatı")
    db_session.add(category)
    db_session.commit()
    db_session.refresh(category)
    return category


@pytest.fixture()
def sample_artwork(db_session: Session, sample_category: Category) -> Artwork:
    artwork = Artwork(
        title="Davut",
        artist="Michelangelo Buonarroti",
        year=1504,
        image_url="https://example.com/david.jpg",
        description="Floransa mermer heykeli",
        category_id=sample_category.id,
    )
    db_session.add(artwork)
    db_session.commit()
    db_session.refresh(artwork)
    return artwork


@pytest.fixture()
def regular_user(db_session: Session) -> User:
    user = User(
        full_name="Sanatsever Kullanıcı",
        email="user@example.com",
        password_hash=get_password_hash("UserPass123!"),
        role="user",
    )
    db_session.add(user)
    db_session.commit()
    db_session.refresh(user)
    return user


@pytest.fixture()
def second_user(db_session: Session) -> User:
    user = User(
        full_name="İkinci Kullanıcı",
        email="second@example.com",
        password_hash=get_password_hash("UserPass123!"),
        role="user",
    )
    db_session.add(user)
    db_session.commit()
    db_session.refresh(user)
    return user


@pytest.fixture()
def admin_user(db_session: Session) -> User:
    admin = User(
        full_name="Galeri Yöneticisi",
        email="admin@example.com",
        password_hash=get_password_hash("AdminPass123!"),
        role="admin",
    )
    db_session.add(admin)
    db_session.commit()
    db_session.refresh(admin)
    return admin


def make_auth_headers(user: User) -> Dict[str, str]:
    token = create_access_token(user_id=user.id, email=user.email, role=user.role)
    return {"Authorization": f"Bearer {token}"}


@pytest.fixture()
def user_headers(regular_user: User) -> Dict[str, str]:
    return make_auth_headers(regular_user)


@pytest.fixture()
def second_user_headers(second_user: User) -> Dict[str, str]:
    return make_auth_headers(second_user)


@pytest.fixture()
def admin_headers(admin_user: User) -> Dict[str, str]:
    return make_auth_headers(admin_user)
