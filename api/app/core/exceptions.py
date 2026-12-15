import logging
from typing import Any, Dict, List

from fastapi import FastAPI, Request, status
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from starlette.exceptions import HTTPException as StarletteHTTPException

logger = logging.getLogger("atelier.exceptions")


def _build_error_payload(
    *,
    detail: str,
    error_code: str,
    path: str,
    errors: List[Dict[str, Any]] | None = None,
) -> Dict[str, Any]:
    payload: Dict[str, Any] = {
        "detail": detail,
        "error_code": error_code,
        "path": path,
    }
    if errors is not None:
        payload["errors"] = errors
    return payload


def _format_validation_error_message(err: Dict[str, Any]) -> str:
    msg = str(err.get("msg", "Geçersiz veri."))
    if msg.startswith("Value error, "):
        msg = msg[len("Value error, ") :]
    loc = [str(part) for part in err.get("loc", []) if part not in ("body", "query", "path")]
    if loc:
        return f"{'.'.join(loc)}: {msg}"
    return msg


async def http_exception_handler(
    request: Request,
    exc: StarletteHTTPException,
) -> JSONResponse:
    detail = exc.detail if isinstance(exc.detail, str) else str(exc.detail)
    return JSONResponse(
        status_code=exc.status_code,
        content=_build_error_payload(
            detail=detail,
            error_code=f"HTTP_{exc.status_code}",
            path=request.url.path,
        ),
        headers=exc.headers,
    )


async def validation_exception_handler(
    request: Request,
    exc: RequestValidationError,
) -> JSONResponse:
    formatted_errors: List[Dict[str, Any]] = []
    messages: List[str] = []

    for err in exc.errors():
        loc = [str(part) for part in err.get("loc", [])]
        message = _format_validation_error_message(err)
        messages.append(message)
        formatted_errors.append(
            {
                "loc": loc,
                "msg": message,
                "type": err.get("type", "value_error"),
            }
        )

    summary = messages[0] if messages else "İstek verisi doğrulanamadı."
    return JSONResponse(
        status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
        content=_build_error_payload(
            detail=summary,
            error_code="VALIDATION_ERROR",
            path=request.url.path,
            errors=formatted_errors,
        ),
    )


async def integrity_exception_handler(
    request: Request,
    exc: IntegrityError,
) -> JSONResponse:
    logger.warning("Veritabanı bütünlük hatası (%s): %s", request.url.path, exc.orig)
    return JSONResponse(
        status_code=status.HTTP_409_CONFLICT,
        content=_build_error_payload(
            detail="Veri bütünlüğü hatası: kayıt zaten mevcut veya geçersiz bir ilişki içeriyor.",
            error_code="INTEGRITY_ERROR",
            path=request.url.path,
        ),
    )


async def sqlalchemy_exception_handler(
    request: Request,
    exc: SQLAlchemyError,
) -> JSONResponse:
    logger.error("Veritabanı hatası (%s): %s", request.url.path, exc, exc_info=True)
    return JSONResponse(
        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
        content=_build_error_payload(
            detail="Veritabanı işlemi sırasında bir hata oluştu.",
            error_code="DATABASE_ERROR",
            path=request.url.path,
        ),
    )


async def unhandled_exception_handler(
    request: Request,
    exc: Exception,
) -> JSONResponse:
    logger.exception("Beklenmeyen sunucu hatası (%s): %s", request.url.path, exc)
    return JSONResponse(
        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
        content=_build_error_payload(
            detail="Sunucu tarafında beklenmeyen bir hata oluştu.",
            error_code="INTERNAL_SERVER_ERROR",
            path=request.url.path,
        ),
    )


def register_exception_handlers(app: FastAPI) -> None:
    """FastAPI uygulamasına merkezi hata yakalayıcılarını kaydeder."""
    app.add_exception_handler(StarletteHTTPException, http_exception_handler)
    app.add_exception_handler(RequestValidationError, validation_exception_handler)
    app.add_exception_handler(IntegrityError, integrity_exception_handler)
    app.add_exception_handler(SQLAlchemyError, sqlalchemy_exception_handler)
    app.add_exception_handler(Exception, unhandled_exception_handler)

    @app.middleware("http")
    async def catch_unhandled_exceptions_middleware(request: Request, call_next):
        try:
            return await call_next(request)
        except Exception as exc:
            return await unhandled_exception_handler(request, exc)
