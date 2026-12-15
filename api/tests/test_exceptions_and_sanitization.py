from fastapi.testclient import TestClient
from sqlalchemy.exc import IntegrityError, SQLAlchemyError

from app.core.database import get_db
from app.main import app


def test_http_404_returns_standard_error_payload(client):
    response = client.get("/api/v1/artworks/99999")
    assert response.status_code == 404
    body = response.json()
    assert body["detail"] == "Sanat eseri bulunamadı."
    assert body["error_code"] == "HTTP_404"
    assert body["path"] == "/api/v1/artworks/99999"


def test_validation_error_returns_422_with_detail_and_errors(client, user_headers, sample_artwork):
    response = client.post(
        "/api/v1/reviews/",
        headers=user_headers,
        json={
            "artwork_id": sample_artwork.id,
            "rating": 99,
            "comment": "   ",
        },
    )
    assert response.status_code == 422
    body = response.json()
    assert body["error_code"] == "VALIDATION_ERROR"
    assert isinstance(body["detail"], str) and body["detail"]
    assert isinstance(body["errors"], list) and len(body["errors"]) >= 1


def test_integrity_error_handler_returns_409(db_session, admin_headers, sample_category):
    class _BrokenSession:
        def query(self, *args, **kwargs):
            return db_session.query(*args, **kwargs)

        def execute(self, *args, **kwargs):
            return db_session.execute(*args, **kwargs)

        def add(self, obj):
            return None

        def commit(self):
            raise IntegrityError("INSERT", {}, Exception("duplicate key"))

    app.dependency_overrides[get_db] = lambda: _BrokenSession()
    try:
        with TestClient(app, raise_server_exceptions=False) as test_client:
            response = test_client.post(
                "/api/v1/artworks/",
                headers=admin_headers,
                json={
                    "title": "Test",
                    "artist": "Test",
                    "year": 1500,
                    "image_url": "https://example.com/a.jpg",
                    "category_id": sample_category.id,
                },
            )
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 409
    body = response.json()
    assert body["error_code"] == "INTEGRITY_ERROR"
    assert "detail" in body


def test_sqlalchemy_and_unhandled_exceptions_return_500_without_leaking_details():
    def _failing_db_sqlalchemy():
        raise SQLAlchemyError("internal db connection string secret")
        yield  # pragma: no cover

    app.dependency_overrides[get_db] = _failing_db_sqlalchemy
    try:
        with TestClient(app, raise_server_exceptions=False) as test_client:
            response = test_client.get("/api/v1/categories/")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 500
    body = response.json()
    assert body["error_code"] == "DATABASE_ERROR"
    assert "secret" not in body["detail"]

    def _failing_unexpected():
        raise RuntimeError("gizli sunucu hatası detayı")
        yield  # pragma: no cover

    app.dependency_overrides[get_db] = _failing_unexpected
    try:
        with TestClient(app, raise_server_exceptions=False) as test_client:
            response = test_client.get("/api/v1/categories/")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 500
    body = response.json()
    assert body["error_code"] == "INTERNAL_SERVER_ERROR"
    assert "gizli sunucu hatası detayı" not in body["detail"]


def test_artwork_and_review_sanitization_strips_html_and_normalizes_whitespace(
    client,
    admin_headers,
    user_headers,
    sample_category,
):
    create_resp = client.post(
        "/api/v1/artworks/",
        headers=admin_headers,
        json={
            "title": "  <script>alert('xss')</script><b>Mona</b>   Lisa  ",
            "artist": "  Leonardo   <i>da</i>\t Vinci  ",
            "year": 1503,
            "image_url": "  https://example.com/mona.jpg  ",
            "description": "   <script>evil()</script>   ",
            "category_id": sample_category.id,
        },
    )
    assert create_resp.status_code == 201
    created = create_resp.json()
    assert created["title"] == "Mona Lisa"
    assert created["artist"] == "Leonardo da Vinci"
    assert created["image_url"] == "https://example.com/mona.jpg"
    assert created["description"] is None

    review_resp = client.post(
        "/api/v1/reviews/",
        headers=user_headers,
        json={
            "artwork_id": created["id"],
            "rating": 4,
            "comment": "  <img src=x onerror=alert(1)>Çok   etkileyici\n\n\n\nbir eser!  ",
        },
    )
    assert review_resp.status_code == 201
    assert review_resp.json()["comment"] == "Çok etkileyici\n\nbir eser!"

    # Yalnızca HTML/script içeren yorum temizlenince boş kalacağı için reddedilmeli
    empty_after_clean = client.post(
        "/api/v1/reviews/",
        headers=user_headers,
        json={
            "artwork_id": created["id"],
            "rating": 3,
            "comment": "<script>alert(1)</script>   ",
        },
    )
    assert empty_after_clean.status_code == 422


def test_user_email_and_full_name_sanitization_across_register_and_login(client):
    register_resp = client.post(
        "/api/v1/auth/register",
        json={
            "full_name": "  <b>Eren</b>   Özünlü  ",
            "email": "  Eren.Test@Example.COM  ",
            "password": "Password123!",
        },
    )
    assert register_resp.status_code == 201
    user_data = register_resp.json()
    assert user_data["full_name"] == "Eren Özünlü"
    assert user_data["email"] == "eren.test@example.com"

    # Büyük/küçük harf ve baştaki/sondaki boşluklarla JSON login çalışmalı
    login_json_resp = client.post(
        "/api/v1/auth/login-json",
        json={
            "email": "  EREN.TEST@EXAMPLE.COM ",
            "password": "Password123!",
        },
    )
    assert login_json_resp.status_code == 200
    assert "access_token" in login_json_resp.json()

    # OAuth2 form login de normalize etmeli
    login_form_resp = client.post(
        "/api/v1/auth/login",
        data={
            "username": " Eren.Test@Example.COM ",
            "password": "Password123!",
        },
    )
    assert login_form_resp.status_code == 200


def test_search_query_sanitization(client, sample_artwork):
    # HTML etiketi ve fazla boşluk temizlenip eşleşme bulunmalı
    resp = client.get("/api/v1/artworks/", params={"q": "  <b>Davut</b>   "})
    assert resp.status_code == 200
    items = resp.json()
    assert len(items) == 1
    assert items[0]["id"] == sample_artwork.id

    # Temizleme sonrası boş kalan q filtresi tüm kayıtları döndürmeli
    blank_resp = client.get("/api/v1/artworks/", params={"q": "<script>x</script>   "})
    assert blank_resp.status_code == 200
    assert len(blank_resp.json()) == 1
