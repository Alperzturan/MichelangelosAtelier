# Michelangelo's Atelier

Klasik ve modern sanat eserlerini dönem/akım bilgileri ve görselleriyle birlikte sunan, kullanıcıların kişisel **Atölyem** koleksiyonu oluşturup eserlere puan ve yorum bırakabildiği, yöneticilerin ise mobil arayüz üzerinden tam CRUD yapabildiği **Flutter + FastAPI** tabanlı tam yığın (full-stack) sanat galerisi uygulaması.

> **Ders:** BLM4587 iOS ile Mobil Uygulama Geliştirme I (Flutter) — 2026–2027 Güz Yarıyılı  
> **Grup:** Michelangelo

| Ad Soyad | Öğrenci No | GitHub |
| :--- | :--- | :--- |
| Eren ÖZÜNLÜ | 23290902 | [@Xhershuss](https://github.com/Xhershuss) |
| Alper ÖZTURAN | 23291491 | [@Alperzturan](https://github.com/Alperzturan) |
| Orhan Yağız TÜREDİ | 23291238 | [@orhanyagiz](https://github.com/orhanyagiz) |

---

## Özellikler

- **Katalog ve Akıllı Filtreleme:** Sanat akımlarına (`categories`) ve eser başlığı/sanatçı adına göre dinamik arama ve filtreleme.
- **Eser Detayı ve Sosyal Etkileşim:** Hero animasyonlu görsel, dönem/sanatçı bilgileri, 1–5 yıldız puanlama ve eleştiri yorumları (`reviews`).
- **Atölyem (Favoriler):** Kullanıcıya özel favori koleksiyonu (`favorites`), yerel senkronizasyon ve kaydırarak çıkarma (`Dismissible`) + geri alma.
- **Kimlik Doğrulama & RBAC:** OAuth2 Password Bearer + JWT (`bcrypt` şifre hashleme), `admin` ve `user` rolleri, `flutter_secure_storage` ile güvenli token saklama.
- **Mobil Üzerinden Tam CRUD (Admin):** `AdminDashboardScreen` ve `ArtworkFormScreen` ile eser ekleme, güncelleme ve onaylı silme (`AlertDialog`). Rol kontrolüne göre admin arayüzü dinamik gizlenir.
- **Responsive Arayüz & Bildirimler:** 320px (küçük telefon), 390px (standart telefon) ve 900px (tablet) boyutlarına uyumlu dinamik 2/3/4 sütunlu galeri grid yapısı ve merkezi `AppSnackBar` bildirimleri.
- **Güvenlik ve Hata Yönetimi:** Merkezi exception handler'lar, girdi temizleme (sanitization), Pydantic doğrulama ve `.env` tabanlı production güvenlik kontrolleri.

---

## Teknoloji Yığını

| Katman | Teknolojiler |
| :--- | :--- |
| **Backend** | Python 3.11+, FastAPI, SQLAlchemy 2.0, Alembic, Pydantic v2, pydantic-settings, PyJWT, passlib/bcrypt, Uvicorn |
| **Veritabanı** | PostgreSQL |
| **Frontend** | Flutter (Dart `>=3.11`), `provider`, `http`, `flutter_secure_storage`, `cached_network_image` |
| **Test** | `pytest` + `httpx` (Backend), `flutter_test` (Frontend) |

---

## Proje Yapısı

```text
MichelangelosAtelier/
├── api/
│   ├── alembic/                  # Veritabanı migration dosyaları
│   ├── app/
│   │   ├── core/                 # config, database, deps, security, exceptions, sanitization
│   │   ├── endpoints/            # auth, users, categories, artworks, favorites, reviews, health
│   │   ├── models/               # SQLAlchemy ORM modelleri
│   │   └── schemas/              # Pydantic istek/yanıt şemaları
│   ├── tests/                    # RBAC, exception, sanitization, validation ve config güvenlik testleri
│   ├── .env.example              # Örnek ortam değişkenleri şablonu
│   ├── requirements.txt
│   ├── run.py                    # HOST/PORT ayarlarıyla Uvicorn başlatıcı
│   └── seed.py                   # Örnek kullanıcılar, 8 kategori ve 65 başyapıt
└── mobile/
    ├── lib/
    │   ├── models/               # Dart veri modelleri
    │   ├── providers/            # Auth, Gallery, Favorites, Review state yönetimi
    │   ├── screens/              # Login, Register, GalleryHome, Detail, Favorites, AdminDashboard, ArtworkForm
    │   ├── services/             # ApiService, AuthService, StorageService
    │   └── widgets/              # AppSnackBar, DeleteArtworkDialog
    └── test/                     # Unit, widget, RBAC/CRUD E2E ve responsive ekran testleri
```

---

## Backend Kurulumu (`api/`)

### 1. Sanal ortam ve bağımlılıklar

```bash
cd api
python -m venv .venv
```

- **Windows (PowerShell):**
  ```powershell
  .\.venv\Scripts\Activate.ps1
  ```
- **macOS / Linux:**
  ```bash
  source .venv/bin/activate
  ```

```bash
pip install -r requirements.txt
```

### 2. PostgreSQL veritabanı

PostgreSQL üzerinde `atelier_db` adında bir veritabanı oluşturun:

```sql
CREATE DATABASE atelier_db;
```

### 3. Ortam değişkenleri (`.env`)

`api/.env.example` dosyasını `api/.env` olarak kopyalayıp kendi bilgilerinize göre düzenleyin:

```powershell
# Windows (PowerShell)
Copy-Item .env.example .env
```

```bash
# macOS / Linux
cp .env.example .env
```

Güvenli bir `SECRET_KEY` üretmek için:

```bash
python -c "import secrets; print(secrets.token_urlsafe(48))"
```

> **Güvenlik Notları:**
> - `api/.env` dosyası `.gitignore` kapsamındadır; **asla Git'e commit etmeyin.**
> - `ENVIRONMENT="production"` ayarlandığında `SECRET_KEY` en az 32 karakterli özel bir değer olmalıdır, `DEBUG=False` olmalı ve `CORS_ORIGINS` içinde `"*"` kullanılamaz.

### 4. Migration ve örnek veri (`seed.py`)

```bash
alembic upgrade head
python seed.py
```

`seed.py` çalıştırıldığında 8 sanat akımı, 65 eser ve aşağıdaki test hesapları eklenir:

| Rol | E-posta | Şifre |
| :--- | :--- | :--- |
| **Admin** | `admin@atelier.com` | `admin123` |
| **User** | `orhan@atelier.com` | `orhan123` |

### 5. API sunucusunu başlatma ve Port Ayarları

```bash
python run.py
```

Varsayılan olarak sunucu `HOST="0.0.0.0"` ve `PORT=8000` ile başlar (`.env` üzerinden değiştirilebilir):

- **Swagger UI:** `http://127.0.0.1:8000/docs`
- **ReDoc:** `http://127.0.0.1:8000/redoc`
- **OpenAPI JSON:** `http://127.0.0.1:8000/api/v1/openapi.json`
- **Sağlık kontrolü:** `http://127.0.0.1:8000/api/v1/health`

---

## Mobil Uygulama Kurulumu (`mobile/`)

```bash
cd mobile
flutter pub get
```

### API Adresi ve Port Yapılandırması

`mobile/lib/services/api_service.dart` platforma göre varsayılan adresi otomatik seçer:

| Ortam | Varsayılan URL |
| :--- | :--- |
| **Android Emülatör** | `http://10.0.2.2:8000` |
| **iOS Simülatör / Web / Masaüstü** | `http://localhost:8000` |
| **Fiziksel Cihaz (Yerel Ağ)** | `--dart-define=API_URL=http://<BILGISAYAR_IP>:8000` |

Uygulamayı çalıştırma:

```bash
# Emülatör / simülatör
flutter run

# Farklı port veya fiziksel cihaz için
flutter run --dart-define=API_URL=http://192.168.1.42:8000
```

---

## API Uç Noktaları Özeti (`/api/v1`)

| Grup | Method & Endpoint | Yetki | Açıklama |
| :--- | :--- | :--- | :--- |
| **Health** | `GET /health` | Herkes | Servis sağlık kontrolü |
| **Auth** | `POST /auth/register` | Herkes | Yeni kullanıcı kaydı |
| **Auth** | `POST /auth/login` | Herkes | JWT token alma (OAuth2 form) |
| **Auth** | `POST /auth/login-json` | Herkes | JWT token alma (JSON — mobil istemci) |
| **Auth** | `GET /auth/me` | Kullanıcı | Aktif kullanıcı profili |
| **Users** | `GET /users/` | **Admin** | Tüm kullanıcıları listele |
| **Categories** | `GET /categories/` | Herkes | Sanat akımlarını listele |
| **Artworks** | `GET /artworks/?category_id=&q=` | Herkes | Eser listeleme, filtreleme ve arama |
| **Artworks** | `GET /artworks/{id}` | Herkes | Tekil eser detayı |
| **Artworks** | `POST /artworks/` | **Admin** | Yeni eser ekleme |
| **Artworks** | `PUT /artworks/{id}` | **Admin** | Eser güncelleme |
| **Artworks** | `DELETE /artworks/{id}` | **Admin** | Eser silme |
| **Reviews** | `GET /reviews/?artwork_id=` | Herkes | Eser incelemelerini listele |
| **Reviews** | `POST /reviews/` | Kullanıcı | 1–5 yıldız puan ve yorum ekle |
| **Favorites** | `GET /favorites/` | Kullanıcı | Kişisel favori koleksiyonu |
| **Favorites** | `POST /favorites/` | Kullanıcı | Eseri favorilere ekle |
| **Favorites** | `DELETE /favorites/{artwork_id}` | Kullanıcı | Eseri favorilerden çıkar |

---

## Testler

### Backend (`api/`)

```bash
cd api
pytest
```

### Frontend (`mobile/`)

```bash
cd mobile
flutter analyze
flutter test
```

### İzole Yerel Demo ve Canlı Android E2E Testi (İsteğe Bağlı)

PostgreSQL verilerinize dokunmadan yalnızca yerel (`127.0.0.1:8000`) SQLite tabanlı demo sunucusunu başlatabilirsiniz. Demo hesapları ve rastgele şifreleri `.gitignore` altındaki `api/.venv/demo-accounts.json` dosyasına yazılır:

```powershell
cd api
.\.venv\Scripts\python.exe demo_server.py
```

Android emülatörü açıkken `mobile/` klasöründen gerçek API'ye karşı canlı CRUD entegrasyon testini çalıştırabilirsiniz:

```powershell
$a = Get-Content ..\api\.venv\demo-accounts.json -Raw | ConvertFrom-Json
flutter test integration_test/artwork_live_test.dart -d <cihaz-id> `
  "--dart-define=E2E_ADMIN_EMAIL=$($a.admin_email)" `
  "--dart-define=E2E_ADMIN_PASSWORD=$($a.admin_password)" `
  "--dart-define=E2E_USER_EMAIL=$($a.user_email)" `
  "--dart-define=E2E_USER_PASSWORD=$($a.user_password)"
```
