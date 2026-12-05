from datetime import datetime
from typing import Optional
from pydantic import BaseModel, ConfigDict, Field

from app.schemas.artwork import ArtworkResponse


class FavoriteCreate(BaseModel):
    artwork_id: int = Field(..., gt=0, description="Favorilere eklenecek sanat eserinin ID'si")


class FavoriteResponse(BaseModel):
    id: int
    user_id: int
    artwork_id: int
    created_at: datetime
    artwork: Optional[ArtworkResponse] = None

    model_config = ConfigDict(from_attributes=True)


class FavoriteDeleteResponse(BaseModel):
    message: str
    artwork_id: int
