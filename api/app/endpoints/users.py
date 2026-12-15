from typing import List

from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.deps import get_current_admin_user
from app.models.user import User
from app.schemas.user import UserResponse

router = APIRouter(prefix="/users", tags=["Users"])


@router.get(
    "/",
    response_model=List[UserResponse],
    summary="Tüm Kullanıcıları Listele (Yalnızca Admin)",
)
def get_users(
    db: Session = Depends(get_db),
    current_admin: User = Depends(get_current_admin_user),
):
    stmt = select(User).order_by(User.id.asc())
    return db.execute(stmt).scalars().all()