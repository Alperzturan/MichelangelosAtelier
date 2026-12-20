# Michelangelo's Atelier

Flutter galeri uygulaması ve FastAPI REST API.

## Windows'ta yerel demo

PowerShell'de, proje kökünden:

```powershell
cd api
py -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe -m pytest -q
.\.venv\Scripts\python.exe demo_server.py
```

Demo, mevcut PostgreSQL verilerine dokunmaz. `127.0.0.1:8000` üzerinde
çalışır ve `api/.venv` içinde ayrı bir SQLite dosyası kullanır. Demo hesapları
ve rastgele şifreleri `api/.venv/demo-accounts.json` dosyasındadır. Bu dosyayı
veya gerçek hesap bilgilerini Git'e eklemeyin. Normal sunucu PostgreSQL
kullanmaya devam eder; PostgreSQL için `example.env` üzerinden kendi yerel
ayarlarınızı yapın ve `python -m alembic upgrade head` çalıştırın.

İkinci bir terminalde:

```powershell
cd mobile
flutter pub get
flutter analyze
flutter test
flutter emulators --launch 'Medium Phone API 37.0'
flutter devices
flutter run -d <cihaz-id>
```

Flutter'ın gördüğü AVD kimliği `Medium_Phone_API_37.0`; `flutter run -d`
ise `flutter devices` çıktısındaki Android cihaz kimliğini alır.

## Canlı Swagger ve mobil CRUD kontrolü

[Swagger UI](http://127.0.0.1:8000/docs) içinde **Authorize** ile demo
kullanıcısıyla giriş yapın. Normal hesapta `POST`, `PUT` ve `DELETE`
`403`; oturumsuzken `401` dönmelidir. Admin hesabıyla test kategorisine
bir eser ekleyin (`201`), GET ile okuyun, güncelleyin (`200`) ve silin
(`200`). Silinen eserin GET isteği `404` dönmelidir. Canlı testleri
yalnızca yerel demo/test veritabanına karşı çalıştırın.

Android emülatörü açıkken `mobile` klasöründen:

```powershell
$a = Get-Content ..\api\.venv\demo-accounts.json -Raw | ConvertFrom-Json
flutter test integration_test/artwork_live_test.dart -d <cihaz-id> `
  "--dart-define=E2E_ADMIN_EMAIL=$($a.admin_email)" `
  "--dart-define=E2E_ADMIN_PASSWORD=$($a.admin_password)" `
  "--dart-define=E2E_USER_EMAIL=$($a.user_email)" `
  "--dart-define=E2E_USER_PASSWORD=$($a.user_password)"
```

Bu test gerçek API'yle normal kullanıcı/admin arayüzlerini, ekleme, okuma,
güncelleme ve silme onayının iki seçeneğini kontrol eder. Ayrı widget testleri
sahte servis kullanır ve backend bağlantısı olmadan çalışır.
