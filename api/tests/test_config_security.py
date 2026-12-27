import pytest
from pydantic import ValidationError

from app.core.config import Settings


def test_default_dev_settings_are_valid():
    cfg = Settings(_env_file=None)
    assert cfg.HOST == "0.0.0.0"
    assert cfg.PORT == 8000
    assert cfg.ENVIRONMENT == "development"
    assert cfg.DEBUG is False


def test_invalid_port_rejected():
    with pytest.raises(ValidationError):
        Settings(_env_file=None, PORT=0)
    with pytest.raises(ValidationError):
        Settings(_env_file=None, PORT=70000)


def test_invalid_environment_rejected():
    with pytest.raises(ValidationError):
        Settings(_env_file=None, ENVIRONMENT="staging")


def test_production_requires_strong_secret_key():
    with pytest.raises(ValidationError):
        Settings(_env_file=None, ENVIRONMENT="production")
    with pytest.raises(ValidationError):
        Settings(_env_file=None, ENVIRONMENT="production", SECRET_KEY="short")
    with pytest.raises(ValidationError):
        Settings(
            _env_file=None,
            ENVIRONMENT="production",
            SECRET_KEY="change-this-to-a-long-random-secret-key-at-least-32-chars",
        )


def test_invalid_host_and_token_expiry_rejected():
    with pytest.raises(ValidationError):
        Settings(_env_file=None, HOST="   ")
    with pytest.raises(ValidationError):
        Settings(_env_file=None, ACCESS_TOKEN_EXPIRE_MINUTES=0)
    with pytest.raises(ValidationError):
        Settings(_env_file=None, ACCESS_TOKEN_EXPIRE_MINUTES=-10)


def test_production_rejects_debug_and_wildcard_cors():
    strong_key = "a" * 40
    with pytest.raises(ValidationError):
        Settings(
            _env_file=None,
            ENVIRONMENT="production",
            SECRET_KEY=strong_key,
            DEBUG=True,
        )
    with pytest.raises(ValidationError):
        Settings(
            _env_file=None,
            ENVIRONMENT="production",
            SECRET_KEY=strong_key,
            CORS_ORIGINS=["*"],
        )


def test_production_valid_configuration():
    strong_key = "a" * 40
    cfg = Settings(
        _env_file=None,
        ENVIRONMENT="production",
        DEBUG=False,
        SECRET_KEY=strong_key,
        CORS_ORIGINS=["https://atelier.example.com"],
    )
    assert cfg.ENVIRONMENT == "production"


def test_database_uri_escapes_special_characters_in_password():
    cfg = Settings(
        _env_file=None,
        POSTGRES_USER="user@domain",
        POSTGRES_PASSWORD="p@ss:word/123#!",
    )
    assert cfg.SQLALCHEMY_DATABASE_URI.startswith("postgresql+psycopg2://")
    assert "user%40domain" in cfg.SQLALCHEMY_DATABASE_URI
    assert "p%40ss%3Aword%2F123%23%21" in cfg.SQLALCHEMY_DATABASE_URI
