from typing import Optional
from pydantic import BaseModel, ConfigDict, Field, field_validator


class ArtworkBase(BaseModel):
    title: str = Field(..., min_length=1, max_length=200, description="Sanat eserinin başlığı")
    artist: str = Field(..., min_length=1, max_length=150, description="Sanatçının adı")
    year: int = Field(..., ge=-3000, le=2100, description="Eserin yapıldığı yıl")
    image_url: str = Field(..., min_length=5, max_length=500, description="Eser görsel URL'si")
    description: Optional[str] = Field(None, description="Eser hakkında açıklama")
    category_id: int = Field(..., gt=0, description="Sanat akımı kategori ID'si")

    @field_validator("title", "artist", "image_url")
    @classmethod
    def strip_and_check_not_empty(cls, value: str) -> str:
        cleaned = value.strip()
        if not cleaned:
            raise ValueError("Bu alan boş bırakılamaz.")
        return cleaned

    @field_validator("image_url")
    @classmethod
    def validate_image_url(cls, value: str) -> str:
        if not (value.startswith("http://") or value.startswith("https://")):
            raise ValueError("Görsel URL'si 'http://' veya 'https://' ile başlamalıdır.")
        return value


class ArtworkCreate(ArtworkBase):
    pass


class ArtworkUpdate(BaseModel):
    title: Optional[str] = Field(None, min_length=1, max_length=200)
    artist: Optional[str] = Field(None, min_length=1, max_length=150)
    year: Optional[int] = Field(None, ge=-3000, le=2100)
    image_url: Optional[str] = Field(None, min_length=5, max_length=500)
    description: Optional[str] = None
    category_id: Optional[int] = Field(None, gt=0)

    @field_validator("title", "artist", "image_url")
    @classmethod
    def strip_optional_not_empty(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        cleaned = value.strip()
        if not cleaned:
            raise ValueError("Bu alan boş bırakılamaz.")
        return cleaned

    @field_validator("image_url")
    @classmethod
    def validate_optional_image_url(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        if not (value.startswith("http://") or value.startswith("https://")):
            raise ValueError("Görsel URL'si 'http://' veya 'https://' ile başlamalıdır.")
        return value


class ArtworkResponse(ArtworkBase):
    id: int

    model_config = ConfigDict(from_attributes=True)


class ArtworkDeleteResponse(BaseModel):
    message: str
    artwork_id: int
