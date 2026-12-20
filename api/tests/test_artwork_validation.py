def test_artwork_update_rejects_null_required_fields(client, sample_artwork, admin_headers):
    url = f"/api/v1/artworks/{sample_artwork.id}"
    for field in ("title", "artist", "year", "image_url", "category_id"):
        response = client.put(url, json={field: None}, headers=admin_headers)
        assert response.status_code == 422, (field, response.text)

    response = client.put(url, json={"description": None}, headers=admin_headers)
    assert response.status_code == 200
    assert response.json()["description"] is None
    assert response.json()["title"] == sample_artwork.title


def test_artwork_update_rejects_image_urls_without_hostname(
    client, sample_artwork, admin_headers
):
    url = f"/api/v1/artworks/{sample_artwork.id}"
    response = client.put(url, json={"image_url": "https://"}, headers=admin_headers)
    assert response.status_code == 422
