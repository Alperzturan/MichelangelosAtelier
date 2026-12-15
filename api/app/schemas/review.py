from datetime import datetime
from typing import Optional
from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.core.sanitization import clean_required_text


class ReviewCreate(BaseModel):
    artwork_id: int = Field(..., gt=0, description="Değerlendirilen sanat eserinin ID'si")
    rating: int = Field(..., ge=1, le=5, description="1 ile 5 arasında yıldız puanı")
    comment: str = Field(..., min_length=1, max_length=500, description="Eser eleştirisi / yorumu")

    @field_validator("comment")
    @classmethod
    def comment_must_not_be_blank(cls, value: str) -> str:
        return clean_required_text(value, field_name="Yorum metni", allow_newlines=True)


class ReviewResponse(BaseModel):
    id: int
    user_id: int
    artwork_id: int
    rating: int
    comment: Optional[str] = ""
    created_at: datetime
    user_name: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)
