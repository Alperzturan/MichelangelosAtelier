import re
from typing import Optional
from urllib.parse import urlsplit

_SCRIPT_STYLE_RE = re.compile(
    r"<\s*(script|style)\b[^>]*>.*?<\s*/\s*\1\s*>",
    re.IGNORECASE | re.DOTALL,
)
_HTML_TAG_RE = re.compile(r"</?[a-zA-Z][^>]*>")
_CONTROL_CHARS_INLINE_RE = re.compile(r"[\x00-\x1f\x7f]")
_CONTROL_CHARS_MULTILINE_RE = re.compile(r"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]")
_MULTI_SPACE_RE = re.compile(r"\s+")
_MULTI_NEWLINE_RE = re.compile(r"\n{3,}")


def strip_html_and_control_chars(value: str, *, allow_newlines: bool = False) -> str:
    """Metindeki script/style bloklarını, HTML etiketlerini ve kontrol karakterlerini temizler."""
    cleaned = _SCRIPT_STYLE_RE.sub("", value)
    cleaned = _HTML_TAG_RE.sub("", cleaned)
    control_re = _CONTROL_CHARS_MULTILINE_RE if allow_newlines else _CONTROL_CHARS_INLINE_RE
    return control_re.sub(" " if not allow_newlines else "", cleaned)


def clean_text(value: str, *, allow_newlines: bool = False) -> str:
    """Metni HTML/kontrol karakterlerinden arındırır ve boşlukları normalize eder."""
    cleaned = strip_html_and_control_chars(value, allow_newlines=allow_newlines)
    if not allow_newlines:
        return _MULTI_SPACE_RE.sub(" ", cleaned).strip()

    normalized_lines = [
        _MULTI_SPACE_RE.sub(" ", line).strip()
        for line in cleaned.replace("\r\n", "\n").replace("\r", "\n").split("\n")
    ]
    joined = "\n".join(normalized_lines).strip()
    return _MULTI_NEWLINE_RE.sub("\n\n", joined)


def clean_required_text(
    value: str,
    *,
    field_name: str = "Bu alan",
    allow_newlines: bool = False,
) -> str:
    """Zorunlu metin alanını temizler; temizleme sonrası boşsa ValueError fırlatır."""
    cleaned = clean_text(value, allow_newlines=allow_newlines)
    if not cleaned:
        raise ValueError(f"{field_name} boş bırakılamaz.")
    return cleaned


def clean_optional_text(
    value: Optional[str],
    *,
    allow_newlines: bool = False,
) -> Optional[str]:
    """İsteğe bağlı metin alanını temizler; boş kalırsa None döndürür."""
    if value is None:
        return None
    cleaned = clean_text(value, allow_newlines=allow_newlines)
    return cleaned or None


def clean_email(value: str) -> str:
    """E-posta adresini kontrol karakterlerinden temizler ve küçük harfe çevirir."""
    cleaned = _CONTROL_CHARS_INLINE_RE.sub("", value).strip().lower()
    if not cleaned:
        raise ValueError("E-posta adresi boş bırakılamaz.")
    return cleaned


def clean_url(value: str) -> str:
    """Görsel URL'sini temizler ve http/https protokolünü doğrular."""
    cleaned = _CONTROL_CHARS_INLINE_RE.sub("", value).strip()
    if not cleaned:
        raise ValueError("Görsel URL'si boş bırakılamaz.")
    if any(ch.isspace() for ch in cleaned):
        raise ValueError("Görsel URL'si boşluk karakteri içeremez.")
    if not (cleaned.startswith("http://") or cleaned.startswith("https://")):
        raise ValueError("Görsel URL'si 'http://' veya 'https://' ile başlamalıdır.")
    try:
        hostname = urlsplit(cleaned).hostname
    except ValueError as exc:
        raise ValueError("Geçersiz görsel URL'si.") from exc
    if not hostname:
        raise ValueError("Görsel URL'si geçerli bir alan adı (host) içermelidir.")
    return cleaned


def clean_search_query(value: Optional[str], max_length: int = 100) -> Optional[str]:
    """Arama sorgusunu temizler, boşsa None döndürür ve uzunluğu sınırlar."""
    if value is None:
        return None
    cleaned = clean_text(value, allow_newlines=False)
    if not cleaned:
        return None
    return cleaned[:max_length]
