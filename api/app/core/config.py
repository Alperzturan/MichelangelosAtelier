from pathlib import Path
from typing import List
from urllib.parse import quote_plus

from pydantic import field_validator, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


API_DIR = Path(__file__).resolve().parent.parent.parent
ENV_FILE_PATH = API_DIR / ".env"

_DEFAULT_DEV_SECRET_KEY = "dev-only-insecure-secret-key-change-in-production"
_EXAMPLE_PLACEHOLDER_SECRET_KEY = (
    "change-this-to-a-long-random-secret-key-at-least-32-chars"
)


class Settings(BaseSettings):
    PROJECT_NAME: str = "Michelangelo's Atelier API"
    VERSION: str = "1.0.0"
    DESCRIPTION: str = "Klasik ve Modern Sanat Galerisi RESTful Web API"
    API_V1_STR: str = "/api/v1"
    ENVIRONMENT: str = "development"
    DEBUG: bool = False

    HOST: str = "0.0.0.0"
    PORT: int = 8000

    CORS_ORIGINS: List[str] = [
        "http://localhost:8000",
        "http://127.0.0.1:8000",
        "http://10.0.2.2:8000",
    ]
    model_config = SettingsConfigDict(
        env_file=ENV_FILE_PATH,
        env_file_encoding="utf-8",
        extra="ignore",
    )

    SECRET_KEY: str = _DEFAULT_DEV_SECRET_KEY
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 60 * 24  # 1 gün (1440 dakika)

    POSTGRES_SERVER: str = "127.0.0.1"
    POSTGRES_PORT: int = 5432
    POSTGRES_USER: str = "postgres"
    POSTGRES_PASSWORD: str = "1234"
    POSTGRES_DB: str = "atelier_db"

    @field_validator("ENVIRONMENT")
    @classmethod
    def validate_environment(cls, value: str) -> str:
        normalized = value.strip().lower()
        if normalized not in {"development", "testing", "production"}:
            raise ValueError(
                "ENVIRONMENT 'development', 'testing' veya 'production' olmalıdır."
            )
        return normalized

    @field_validator("HOST")
    @classmethod
    def validate_host(cls, value: str) -> str:
        normalized = value.strip()
        if not normalized:
            raise ValueError("HOST boş bırakılamaz.")
        return normalized

    @field_validator("PORT", "POSTGRES_PORT")
    @classmethod
    def validate_port(cls, value: int) -> int:
        if not (1 <= value <= 65535):
            raise ValueError("Port numarası 1 ile 65535 arasında olmalıdır.")
        return value

    @field_validator("ACCESS_TOKEN_EXPIRE_MINUTES")
    @classmethod
    def validate_token_expire_minutes(cls, value: int) -> int:
        if value <= 0:
            raise ValueError("ACCESS_TOKEN_EXPIRE_MINUTES 0'dan büyük olmalıdır.")
        return value

    @model_validator(mode="after")
    def validate_production_security(self) -> "Settings":
        if self.ENVIRONMENT == "production":
            if (
                not self.SECRET_KEY
                or self.SECRET_KEY in {
                    _DEFAULT_DEV_SECRET_KEY,
                    _EXAMPLE_PLACEHOLDER_SECRET_KEY,
                }
                or len(self.SECRET_KEY) < 32
            ):
                raise ValueError(
                    "Production ortamında SECRET_KEY en az 32 karakterlik güvenli bir değer olmalıdır."
                )
            if self.DEBUG:
                raise ValueError("Production ortamında DEBUG=False olmalıdır.")
            if "*" in self.CORS_ORIGINS:
                raise ValueError(
                    "Production ortamında CORS_ORIGINS wildcard ('*') olamaz."
                )
        return self

    @property
    def SQLALCHEMY_DATABASE_URI(self) -> str:
        encoded_user = quote_plus(self.POSTGRES_USER)
        encoded_password = quote_plus(self.POSTGRES_PASSWORD)
        return (
            f"postgresql+psycopg2://{encoded_user}:{encoded_password}"
            f"@{self.POSTGRES_SERVER}:{self.POSTGRES_PORT}/{self.POSTGRES_DB}"
        )


settings = Settings()
