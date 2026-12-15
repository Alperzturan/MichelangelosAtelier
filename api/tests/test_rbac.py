from datetime import timedelta

from app.core.security import create_access_token


def test_unauthenticated_requests_return_401(client, sample_artwork):
    protected_calls = [
        ("get", "/api/v1/auth/me", None),
        ("get", "/api/v1/users/", None),
        ("get", "/api/v1/favorites/", None),
        ("post", "/api/v1/favorites/", {"artwork_id": sample_artwork.id}),
        ("delete", f"/api/v1/favorites/{sample_artwork.id}", None),
        (
            "post",
            "/api/v1/reviews/",
            {"artwork_id": sample_artwork.id, "rating": 5, "comment": "Harika"},
        ),
        (
            "post",
            "/api/v1/artworks/",
            {
                "title": "Yeni Eser",
                "artist": "Sanatçı",
                "year": 1500,
                "image_url": "https://example.com/art.jpg",
                "category_id": sample_artwork.category_id,
            },
        ),
        ("put", f"/api/v1/artworks/{sample_artwork.id}", {"title": "Güncel"}),
        ("delete", f"/api/v1/artworks/{sample_artwork.id}", None),
    ]

    for method, url, payload in protected_calls:
        response = getattr(client, method)(url, json=payload) if payload else getattr(client, method)(url)
        assert response.status_code == 401, f"{method.upper()} {url} için 401 bekleniyordu"
        assert "detail" in response.json()


def test_invalid_and_expired_tokens_return_401(client, regular_user):
    malformed_headers = {"Authorization": "Bearer gecersiz.jwt.token"}
    assert client.get("/api/v1/auth/me", headers=malformed_headers).status_code == 401

    expired_token = create_access_token(
        user_id=regular_user.id,
        email=regular_user.email,
        role=regular_user.role,
        expires_delta=timedelta(minutes=-5),
    )
    expired_headers = {"Authorization": f"Bearer {expired_token}"}
    response = client.get("/api/v1/auth/me", headers=expired_headers)
    assert response.status_code == 401
    assert response.json()["detail"]


def test_regular_user_is_forbidden_on_admin_endpoints(
    client,
    user_headers,
    sample_category,
    sample_artwork,
):
    create_resp = client.post(
        "/api/v1/artworks/",
        headers=user_headers,
        json={
            "title": "Yetkisiz Eser",
            "artist": "Test Sanatçı",
            "year": 1505,
            "image_url": "https://example.com/unauth.jpg",
            "category_id": sample_category.id,
        },
    )
    assert create_resp.status_code == 403
    assert "admin" in create_resp.json()["detail"].lower()

    update_resp = client.put(
        f"/api/v1/artworks/{sample_artwork.id}",
        headers=user_headers,
        json={"title": "Değiştirilemez"},
    )
    assert update_resp.status_code == 403

    delete_resp = client.delete(
        f"/api/v1/artworks/{sample_artwork.id}",
        headers=user_headers,
    )
    assert delete_resp.status_code == 403

    users_resp = client.get("/api/v1/users/", headers=user_headers)
    assert users_resp.status_code == 403


def test_regular_user_can_access_user_and_public_endpoints(
    client,
    user_headers,
    second_user_headers,
    sample_artwork,
):
    assert client.get("/api/v1/categories/").status_code == 200
    assert client.get("/api/v1/artworks/").status_code == 200
    assert client.get(f"/api/v1/artworks/{sample_artwork.id}").status_code == 200

    me_resp = client.get("/api/v1/auth/me", headers=user_headers)
    assert me_resp.status_code == 200
    assert me_resp.json()["role"] == "user"

    fav_add = client.post(
        "/api/v1/favorites/",
        headers=user_headers,
        json={"artwork_id": sample_artwork.id},
    )
    assert fav_add.status_code == 201

    # Başka bir kullanıcı kendi favorisi olmayan kaydı silememeli
    other_delete = client.delete(
        f"/api/v1/favorites/{sample_artwork.id}",
        headers=second_user_headers,
    )
    assert other_delete.status_code == 404

    fav_list = client.get("/api/v1/favorites/", headers=user_headers)
    assert fav_list.status_code == 200
    assert len(fav_list.json()) == 1

    review_resp = client.post(
        "/api/v1/reviews/",
        headers=user_headers,
        json={
            "artwork_id": sample_artwork.id,
            "rating": 5,
            "comment": "Mermer işçiliği kusursuz.",
        },
    )
    assert review_resp.status_code == 201
    assert review_resp.json()["rating"] == 5

    fav_del = client.delete(
        f"/api/v1/favorites/{sample_artwork.id}",
        headers=user_headers,
    )
    assert fav_del.status_code == 200


def test_admin_can_perform_full_artwork_crud_and_list_users_safely(
    client,
    admin_headers,
    sample_category,
    regular_user,
):
    create_resp = client.post(
        "/api/v1/artworks/",
        headers=admin_headers,
        json={
            "title": "Sistina Şapeli Tavanı",
            "artist": "Michelangelo Buonarroti",
            "year": 1512,
            "image_url": "https://example.com/sistine.jpg",
            "description": "Vatikan freski",
            "category_id": sample_category.id,
        },
    )
    assert create_resp.status_code == 201
    artwork_id = create_resp.json()["id"]

    update_resp = client.put(
        f"/api/v1/artworks/{artwork_id}",
        headers=admin_headers,
        json={"year": 1511},
    )
    assert update_resp.status_code == 200
    assert update_resp.json()["year"] == 1511

    users_resp = client.get("/api/v1/users/", headers=admin_headers)
    assert users_resp.status_code == 200
    users_payload = users_resp.json()
    assert len(users_payload) >= 2
    for user_item in users_payload:
        assert "password_hash" not in user_item

    delete_resp = client.delete(
        f"/api/v1/artworks/{artwork_id}",
        headers=admin_headers,
    )
    assert delete_resp.status_code == 200
    assert delete_resp.json()["artwork_id"] == artwork_id
    assert client.get(f"/api/v1/artworks/{artwork_id}").status_code == 404
