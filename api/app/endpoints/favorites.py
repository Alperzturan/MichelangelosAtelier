from typing import List
from fastapi import APIRouter, Depends, HTTPException, Path, status
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session, joinedload

from app.core.database import get_db
from app.core.deps import get_current_user
from app.models.artwork import Artwork
from app.models.favorite import Favorite
from app.models.user import User
from app.schemas.favorite import FavoriteCreate, FavoriteDeleteResponse, FavoriteResponse

router = APIRouter(prefix="/favorites", tags=["Favorites"])


@router.get(
    "/",
    response_model=List[FavoriteResponse],
    summary="Giriş Yapmış Kullanıcının Favorilerini Listele",
)
def get_my_favorites(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    stmt = (
        select(Favorite)
        .options(joinedload(Favorite.artwork))
        .where(Favorite.user_id == current_user.id)
        .order_by(Favorite.created_at.desc(), Favorite.id.desc())
    )
    favorites = db.execute(stmt).scalars().all()
    return favorites


@router.post(
    "/",
    response_model=FavoriteResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Sanat Eserini Favorilere Ekle",
)
def add_favorite(
    favorite_in: FavoriteCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    artwork = db.execute(
        select(Artwork).where(Artwork.id == favorite_in.artwork_id)
    ).scalar_one_or_none()
    if artwork is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Favorilere eklenmek istenen sanat eseri bulunamadı.",
        )

    existing_favorite = db.execute(
        select(Favorite).where(
            Favorite.user_id == current_user.id,
            Favorite.artwork_id == favorite_in.artwork_id,
        )
    ).scalar_one_or_none()
    if existing_favorite is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Bu eser zaten favorilerinizde bulunuyor.",
        )

    new_favorite = Favorite(
        user_id=current_user.id,
        artwork_id=favorite_in.artwork_id,
    )
    db.add(new_favorite)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Bu eser zaten favorilerinizde bulunuyor.",
        )

    created_favorite = db.execute(
        select(Favorite)
        .options(joinedload(Favorite.artwork))
        .where(Favorite.id == new_favorite.id)
    ).scalar_one()
    return created_favorite


@router.delete(
    "/{artwork_id}",
    response_model=FavoriteDeleteResponse,
    summary="Sanat Eserini Favorilerden Çıkar",
)
def remove_favorite(
    artwork_id: int = Path(..., gt=0, description="Favorilerden çıkarılacak sanat eseri ID'si"),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
):
    favorite = db.execute(
        select(Favorite).where(
            Favorite.user_id == current_user.id,
            Favorite.artwork_id == artwork_id,
        )
    ).scalar_one_or_none()
    if favorite is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Favorilerinizde bu esere ait kayıt bulunamadı.",
        )

    db.delete(favorite)
    db.commit()
    return FavoriteDeleteResponse(
        message="Eser favorilerden çıkarıldı.",
        artwork_id=artwork_id,
    )
