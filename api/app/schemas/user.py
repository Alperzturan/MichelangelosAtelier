
from datetime import datetime
from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator

from app.core.sanitization import clean_email, clean_required_text

# Frontend ile etkileşimde bulunacak olan kullanıcı veri modelleri 


class UserBase(BaseModel):
    full_name: str = Field(..., min_length=2, max_length=100, description="Kullanıcının tam adı")
    email: EmailStr = Field(..., description="Geçerli bir e-posta adresi")

    @field_validator("full_name")
    @classmethod
    def sanitize_full_name(cls, value: str) -> str:
        cleaned = clean_required_text(value, field_name="Ad soyad")
        if len(cleaned) < 2:
            raise ValueError("Ad soyad en az 2 karakter olmalıdır.")
        return cleaned

    @field_validator("email", mode="before")
    @classmethod
    def normalize_email(cls, value: str) -> str:
        if isinstance(value, str):
            return clean_email(value)
        return value


# POST /auth/register data
class UserCreate(UserBase):
    password: str = Field(..., min_length=6, max_length=100, description="En az 6 karakterli şifre")


# POST /auth/login-json data
class UserLogin(BaseModel):
    email: EmailStr
    password: str

    @field_validator("email", mode="before")
    @classmethod
    def normalize_login_email(cls, value: str) -> str:
        if isinstance(value, str):
            return clean_email(value)
        return value


# Genel response
class UserResponse(UserBase):
    id: int
    role: str
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)