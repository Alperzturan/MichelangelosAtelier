import pytest
from pydantic import ValidationError

from app.schemas.artwork import ArtworkCreate, ArtworkUpdate


def test_artwork_update_rejects_explicit_null_required_fields():
    for field, value in [
        ("title", None),
        ("artist", None),
        ("year", None),
        ("image_url", None),
        ("category_id", None),
    ]:
        with pytest.raises(ValidationError):
            ArtworkUpdate(**{field: value})


def test_artwork_url_requires_valid_hostname():
    for bad_url in ["https://", "http:///missing-host", "http://[::1"]:
        with pytest.raises(ValidationError):
            ArtworkCreate(
                title="David",
                artist="Michelangelo",
                year=1504,
                image_url=bad_url,
                category_id=1,
            )


def test_artwork_update_allows_clearing_optional_description():
    payload = ArtworkUpdate(description=None)
    assert payload.description is None
