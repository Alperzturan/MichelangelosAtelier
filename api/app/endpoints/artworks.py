from typing import List, Optional
from fastapi import APIRouter, Depends, HTTPException, Path, Query, status
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.deps import get_current_admin_user
from app.core.sanitization import clean_search_query
from app.models.artwork import Artwork
from app.models.category import Category
from app.models.user import User
from app.schemas.artwork import (
    ArtworkCreate,
    ArtworkDeleteResponse,
    ArtworkResponse,
    ArtworkUpdate,
)

router = APIRouter(prefix="/artworks", tags=["Artworks"])


@router.get("/", response_model=List[ArtworkResponse], summary="Sanat Eserlerini Listele ve Filtrele")
def get_artworks(
    category_id: Optional[int] = Query(None, description="Sanat akımı kategori ID"),
    q: Optional[str] = Query(None, description="Başlık veya sanatçı arama sorgusu"),
    db: Session = Depends(get_db),
):
    stmt = select(Artwork)

    if category_id is not None:
        stmt = stmt.where(Artwork.category_id == category_id)

    cleaned_query = clean_search_query(q)
    if cleaned_query:
        search_filter = f"%{cleaned_query}%"
        stmt = stmt.where(
            or_(
                Artwork.title.ilike(search_filter),
                Artwork.artist.ilike(search_filter),
            )
        )

    artworks = db.execute(stmt).scalars().all()
    return artworks


@router.get("/{artwork_id}", response_model=ArtworkResponse, summary="Tekil Eser Detayı")
def get_artwork_detail(
    artwork_id: int = Path(..., gt=0, description="Sanat eseri ID'si"),
    db: Session = Depends(get_db),
):
    stmt = select(Artwork).where(Artwork.id == artwork_id)
    artwork = db.execute(stmt).scalar_one_or_none()
    if artwork is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Sanat eseri bulunamadı.",
        )
    return artwork


@router.post(
    "/",
    response_model=ArtworkResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Yeni Sanat Eseri Ekle (Yalnızca Admin)",
)
def create_artwork(
    artwork_in: ArtworkCreate,
    db: Session = Depends(get_db),
    current_admin: User = Depends(get_current_admin_user),
):
    category = db.execute(
        select(Category).where(Category.id == artwork_in.category_id)
    ).scalar_one_or_none()
    if category is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Belirtilen sanat akımı (kategori) bulunamadı.",
        )

    new_artwork = Artwork(**artwork_in.model_dump())
    db.add(new_artwork)
    db.commit()
    db.refresh(new_artwork)
    return new_artwork


@router.put(
    "/{artwork_id}",
    response_model=ArtworkResponse,
    summary="Sanat Eserini Güncelle (Yalnızca Admin)",
)
def update_artwork(
    artwork_in: ArtworkUpdate,
    artwork_id: int = Path(..., gt=0, description="Güncellenecek sanat eseri ID'si"),
    db: Session = Depends(get_db),
    current_admin: User = Depends(get_current_admin_user),
):
    artwork = db.execute(
        select(Artwork).where(Artwork.id == artwork_id)
    ).scalar_one_or_none()
    if artwork is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Güncellenecek sanat eseri bulunamadı.",
        )

    update_data = artwork_in.model_dump(exclude_unset=True)
    if not update_data:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Güncelleme için en az bir alan gönderilmelidir.",
        )

    if "category_id" in update_data:
        category = db.execute(
            select(Category).where(Category.id == update_data["category_id"])
        ).scalar_one_or_none()
        if category is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Belirtilen sanat akımı (kategori) bulunamadı.",
            )

    for field, value in update_data.items():
        setattr(artwork, field, value)

    db.commit()
    db.refresh(artwork)
    return artwork


@router.delete(
    "/{artwork_id}",
    response_model=ArtworkDeleteResponse,
    summary="Sanat Eserini Sil (Yalnızca Admin)",
)
def delete_artwork(
    artwork_id: int = Path(..., gt=0, description="Silinecek sanat eseri ID'si"),
    db: Session = Depends(get_db),
    current_admin: User = Depends(get_current_admin_user),
):
    artwork = db.execute(
        select(Artwork).where(Artwork.id == artwork_id)
    ).scalar_one_or_none()
    if artwork is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Silinecek sanat eseri bulunamadı.",
        )

    db.delete(artwork)
    db.commit()
    return ArtworkDeleteResponse(
        message="Sanat eseri başarıyla silindi.",
        artwork_id=artwork_id,
    )
