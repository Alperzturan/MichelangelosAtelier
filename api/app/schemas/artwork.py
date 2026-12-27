from typing import Optional
from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.core.sanitization import (
    clean_optional_text,
    clean_required_text,
    clean_url,
)


class ArtworkBase(BaseModel):
    title: str = Field(..., min_length=1, max_length=200, description="Sanat eserinin başlığı")
    artist: str = Field(..., min_length=1, max_length=150, description="Sanatçının adı")
    year: int = Field(..., ge=-3000, le=2100, description="Eserin yapıldığı yıl")
    image_url: str = Field(..., min_length=5, max_length=500, description="Eser görsel URL'si")
    description: Optional[str] = Field(None, description="Eser hakkında açıklama")
    category_id: int = Field(..., gt=0, description="Sanat akımı kategori ID'si")

    @field_validator("title", "artist")
    @classmethod
    def sanitize_required_fields(cls, value: str) -> str:
        return clean_required_text(value)

    @field_validator("description")
    @classmethod
    def sanitize_description(cls, value: Optional[str]) -> Optional[str]:
        return clean_optional_text(value, allow_newlines=True)

    @field_validator("image_url")
    @classmethod
    def validate_image_url(cls, value: str) -> str:
        return clean_url(value)


class ArtworkCreate(ArtworkBase):
    pass


class ArtworkUpdate(BaseModel):
    title: Optional[str] = Field(None, min_length=1, max_length=200)
    artist: Optional[str] = Field(None, min_length=1, max_length=150)
    year: Optional[int] = Field(None, ge=-3000, le=2100)
    image_url: Optional[str] = Field(None, min_length=5, max_length=500)
    description: Optional[str] = None
    category_id: Optional[int] = Field(None, gt=0)

    @field_validator("title", "artist", "year", "image_url", "category_id", mode="before")
    @classmethod
    def reject_null_required_fields(cls, value):
        if value is None:
            raise ValueError("Bu alan null olarak gönderilemez.")
        return value

    @field_validator("title", "artist")
    @classmethod
    def sanitize_optional_required_fields(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        return clean_required_text(value)

    @field_validator("description")
    @classmethod
    def sanitize_optional_description(cls, value: Optional[str]) -> Optional[str]:
        return clean_optional_text(value, allow_newlines=True)

    @field_validator("image_url")
    @classmethod
    def validate_optional_image_url(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        return clean_url(value)


class ArtworkResponse(ArtworkBase):
    id: int

    model_config = ConfigDict(from_attributes=True)


class ArtworkDeleteResponse(BaseModel):
    message: str
    artwork_id: int
