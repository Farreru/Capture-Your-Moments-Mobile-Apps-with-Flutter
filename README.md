# Capture Your Moment

Aplikasi mobile jurnal instan bergaya **Warm Nostalgia Instant Journal** yang dibangun secara **offline-first** menggunakan **Flutter (Material 3)** dan disinkronkan dengan **FastAPI + SQLite** backend.

> **Production API:** `https://api-capture.dev-bisa.my.id`  
> **Health Check:** `GET https://api-capture.dev-bisa.my.id/health`

---

## Daftar Isi

1. [Struktur Proyek](#struktur-proyek)
2. [Arsitektur Sistem](#arsitektur-sistem)
3. [Flutter Mobile App (`app/`)](#flutter-mobile-app-app)
   - [Tech Stack](#tech-stack-app)
   - [Design System](#design-system)
   - [Daftar Layar & Fitur](#daftar-layar--fitur)
   - [Mekanisme Offline-First Sync](#mekanisme-offline-first-sync)
   - [Permissions (Android & iOS)](#permissions-android--ios)
   - [Cara Menjalankan App](#cara-menjalankan-app)
   - [Mengubah Server URL](#mengubah-server-url)
   - [Pengujian & Analisis Statis](#pengujian--analisis-statis)
4. [Backend API (`backend/`)](#backend-api-backend)
   - [Tech Stack](#tech-stack-backend)
   - [Skema Database](#skema-database)
   - [Kontrak REST API](#kontrak-rest-api)
   - [Format Error & Keamanan](#format-error--keamanan)
   - [Cara Menjalankan Backend](#cara-menjalankan-backend)
5. [Pemetaan Materi Pelatihan (Day 1 & Day 2)](#pemetaan-materi-pelatihan-day-1--day-2)
6. [Referensi Desain (`design/`)](#referensi-desain-design)

---

## Struktur Proyek

```text
capture_your_moment/
├── app/                                 # Aplikasi Flutter (package: capture_your_moment)
│   ├── lib/
│   │   ├── config/                      # Konfigurasi API & konstanta timeout
│   │   ├── models/                      # Model Moment & katalog 6 Mood kanonis
│   │   ├── data/                        # Singleton AppDatabase (SQLite) & Repositories
│   │   ├── services/                    # ApiService, SyncService, Location, Device, Connectivity, SecureStorage
│   │   ├── controllers/                 # ChangeNotifier controllers (tanpa Bloc/Riverpod/Provider)
│   │   ├── pages/                       # Semua halaman aplikasi (Login s.d. Private Vault)
│   │   ├── widgets/                     # Komponen reusable (PolaroidCard, TextMomentCard, AppShell, dll.)
│   │   ├── theme/                       # Material 3 ThemeData Light & Dark (Plus Jakarta Sans)
│   │   ├── router/                      # go_router + ShellRoute + auth redirect guard
│   │   └── utils/                       # Haversine, stability sensor, validator, formatter tanggal
│   ├── test/                            # Unit test, MockClient API test, dan Widget test
│   ├── android/ & ios/                  # Konfigurasi izin perangkat Android & iOS
│   └── pubspec.yaml
├── backend/                             # Backend REST API (FastAPI + SQLite)
│   ├── main.py                          # Endpoint auth, CRUD moments, upload foto, explore, health
│   ├── requirements.txt                 # Dependensi Python
│   ├── Dockerfile                       # Image Python 3.12-slim (TZ Asia/Jakarta)
│   └── docker-compose.yml               # Konfigurasi container & volume uploads
├── design/                              # Referensi UI Stitch & panduan desain
│   └── stitch_capture_your_moment_app/  # screen.png, code.html, dan DESIGN.md
└── README.md                            # Dokumentasi utama proyek ini
```

---

## Arsitektur Sistem

```mermaid
flowchart LR
    subgraph Mobile["Flutter App (app/)"]
        UI["Pages & Widgets"] --> CTRL["Controllers\n(ChangeNotifier + ListenableBuilder)"]
        CTRL --> REPO["Repositories"]
        REPO --> DB[("SQLite\nAppDatabase")]
        CTRL --> SYNC["SyncService"]
        SYNC --> DB
        SYNC --> API["ApiService\n(HTTPS Only)"]
        UI --> DEV["Device APIs\nGPS • Camera • Sensor • Connectivity • SecureStorage"]
    end

    subgraph Server["FastAPI Backend (backend/)"]
        FAST["FastAPI + Uvicorn\nmain.py"] --> SDB[("SQLite\nmoments.db")]
        FAST --> UPL[("Static Files\n/uploads")]
    end

    API <-->|"JSON / Multipart\nBearer Token"| FAST
```

---

## Flutter Mobile App (`app/`)

### Tech Stack (App)

| Kategori | Paket |
| --- | --- |
| Navigasi | `go_router` (`ShellRoute` + auth redirect guard) |
| Database Lokal | `sqflite`, `path` (`PRAGMA foreign_keys = ON`, index `updated_at`) |
| State Management | Bawaan Flutter (`ChangeNotifier` + `ListenableBuilder`) |
| Networking & Storage | `http`, `flutter_secure_storage` |
| Peta & Lokasi | `flutter_map`, `latlong2`, `geolocator` + Nominatim reverse geocoding |
| Media & Sensor | `image_picker`, `sensors_plus`, `connectivity_plus`, `device_info_plus` |
| Tipografi & Format | `google_fonts` (Plus Jakarta Sans), `intl` |
| Testing | `flutter_test`, `flutter_lints`, `sqflite_common_ffi`, `http/testing.dart` (`MockClient`) |

### Design System

Mengikuti panduan **Warm Nostalgia Instant Journal** (`design/stitch_capture_your_moment_app/warm_nostalgia_instant_journal/DESIGN.md`):

- **Light Mode:** Canvas `#FFF9F6`, Surface `#FFFFFF`, Primary Coral `#FF6B5B`, Primary Container `#FFE8E5`, Secondary Navy `#1E2A44`, Tertiary Mint `#2EC4B6`, Muted `#64748B`, Error `#BA1A1A`.
- **Dark Mode:** Background `#121824`, Surface `#1A2234`, Primary `#FF8A7C`, Text `#FFE8E5`, Tertiary `#45E2D4`. Mengikuti sistem secara default, dapat diubah di menu **Profile**.
- **Komponen Utama:** `PolaroidCard` (rasio 4:5, radius 18px, padding bawah 24px), `TextMomentCard` (6 pilihan warna), `MoodChip`, `ConnectivityBadge`, `LocationCard`, `MenuCard`, `EmptyState`, `ErrorState`, `LoadingState`.
- **Daftar Mood Kanonis:** `nostalgic` (✨ Nostalgic), `cozy` (☕ Cozy), `calm` (🌿 Calm), `energized` (⚡ Energized), `adventurous` (🌊 Adventurous), `reflective` (🌙 Reflective).

### Daftar Layar & Fitur

| # | Layar | Fitur Utama |
| --- | --- | --- |
| 0 | **Login / Register** | Toggle Login & Register, validasi username (min 3) & password (min 6), show/hide password, auto-login setelah register, token tersimpan di `flutter_secure_storage`. |
| 1 | **Home Feed** | Filter chip mood, header *Journal Stream* + jumlah entri + kota saat ini, kartu Polaroid & Text Card, jarak Haversine, ikon *Not synced*, hapus dengan konfirmasi, pull-to-refresh sync. |
| 2 | **New Moment** | Toggle *Camera Moment* (Kamera/Galeri, `imageQuality: 80`, `maxWidth: 1600`) & *Colored Text Card* (6 warna), bar stabilitas accelerometer (*Hold steady* / *Device is moving*), counter caption 280 karakter, mood chip, toggle *Share to Explore*, stempel lokasi GPS + Nominatim, auto-fill `deviceInfo`. |
| 3 | **Moment Detail** | Tampilan besar Polaroid/Text Card, kartu *Location Spotted* dengan mini `FlutterMap` + tombol *View on Map*, kartu *Details* (perangkat, waktu lokal, status sinkronisasi), edit bottom sheet (`caption`, `mood`, `is_public`), hapus dengan konfirmasi. |
| 4 | **Moment Map + Filter Sheet** | Peta OpenStreetMap interaktif, pin foto/emoji, penanda lokasi pengguna berdenyut, tombol recenter & filter, quick-filter mood, floating mini card saat pin diketuk, draggable bottom sheet GPS + live tracking (`distanceFilter: 10`), serta modal filter (pencarian, radius Haversine 0.5–25 km, multi-select mood, medium, rentang waktu, live preview jumlah hasil). |
| 5 | **Explore** | Grid masonry 2 kolom dari `GET /explore`, pencarian & filter mood lokal, infinite scroll (`offset += 20`), pull-to-refresh, banner offline/error yang tetap mempertahankan item terakhir, detail read-only. |
| 6 | **Profile & Diagnostics** | Statistik (Moments, Locations unik, Unsynced), switch Dark Mode, tombol *Sync now*, Logout (hapus token & data lokal), serta halaman diagnostik: **Device Info**, **Network Status**, dan **Sensor Test**. |
| 7 | **Private Vault** | Banner enkripsi hardware Keystore/SecureStorage, penyimpanan PIN/token dengan masking 4 karakter terakhir (`••••a9f2`), konfigurasi **Server URL** (validasi HTTPS + reset default), dan tombol **Test Connection** (`GET /health` + latency ms). |

### Mekanisme Offline-First Sync

1. **Tulis ke SQLite terlebih dahulu:** setiap aksi create, edit, dan delete langsung memperbarui UI tanpa menunggu jaringan.
2. **Push saat online:**
   - *Pending delete* (`is_deleted = 1`) → `DELETE /moments/{id}` lalu hapus permanen di lokal.
   - *Create baru* (`server_id == null`) → `POST /moments` (multipart) lalu simpan `serverId`, `photoUrl`, dan `isSynced = true`.
   - *Edit* (`server_id != null && is_synced == 0`) → `PUT /moments/{id}` lalu tandai `isSynced = true`.
3. **Pull & Merge:** `GET /moments` digabung berdasarkan `serverId` (data server menang untuk `caption`, `mood`, dan `is_public`).
4. **Pemicu Sync:** saat aplikasi dibuka, setelah login, pull-to-refresh, tombol *Sync now*, dan otomatis ketika koneksi berubah dari **Offline → Online**.

### Permissions (Android & iOS)

- **Android (`app/android/app/src/main/AndroidManifest.xml`):** `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `CAMERA`.
- **iOS (`app/ios/Runner/Info.plist`):** `NSLocationWhenInUseUsageDescription`, `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`.

### Cara Menjalankan App

```bash
cd app
flutter pub get
flutter run
```

### Mengubah Server URL

- **Default:** Ubah `ApiConfig.defaultBaseUrl` di `app/lib/config/api_config.dart`.
- **Langsung dari Aplikasi:** Buka **Profile → Private Vault → Server URL**, masukkan URL `https://...`, tekan **Save URL**, lalu verifikasi dengan **Test Connection**.

### Pengujian & Analisis Statis

```bash
cd app
flutter analyze   # 0 issues
flutter test      # 18 tests (unit, ApiService MockClient, widget)
```

Cakupan tes:
- **Unit (`test/unit_test.dart`):** jarak Haversine, validator caption/username/password/HTTPS URL, katalog 6 mood, serialisasi `Moment` (`toMap`/`fromMap`/`fromJson`), kalkulasi stabilitas sensor, dan masking token (`••••a9f2`).
- **API MockClient (`test/api_service_test.dart`):** login sukses, mapping `{"error": "..."}` → `ApiException`, `401` → `AuthException` + callback logout, penolakan URL non-HTTPS tanpa mengirim request, dan `TimeoutException` → `NetworkException`.
- **Widget (`test/widget_test.dart`):** validasi form Login, bottom navigation `AppShell` + Capture FAB, dan `EmptyState` pada Home Feed saat data kosong.

---

## Backend API (`backend/`)

### Tech Stack (Backend)

- **Framework:** FastAPI (`>=0.115.0`) + Uvicorn (`>=0.30.0`) + `python-multipart`
- **Database:** SQLite bawaan Python (`moments.db`, `PRAGMA foreign_keys = ON`)
- **Keamanan Password:** PBKDF2-HMAC-SHA256 (100.000 iterasi + salt acak 16 byte)
- **Autentikasi:** Bearer token acak 64 hex (`secrets.token_hex(32)`), diperbarui setiap login
- **Storage Foto:** File lokal di `backend/uploads/` yang di-mount sebagai static files di `/uploads/<uuid>.(jpg|png)` (maksimal 5 MB)

### Skema Database

- **`users`:** `id` (PK), `username` (UNIQUE), `password_hash`, `token`, `created_at` (ISO 8601 UTC)
- **`moments`:** `id` (PK), `user_id` (FK → `users.id` `ON DELETE CASCADE`), `caption`, `mood`, `color`, `photo_path`, `latitude`, `longitude`, `address`, `device_info`, `is_public` (0/1), `created_at`, `updated_at`
- **Index:** `idx_moments_updated_at` pada `moments(updated_at)`

### Kontrak REST API

| Method | Endpoint | Auth | Deskripsi |
| --- | --- | --- | --- |
| `GET` | `/health` | Tidak | Health check → `{"status": "ok"}` |
| `POST` | `/auth/register` | Tidak | Daftar akun JSON `{username, password}` → `201 {id, username, created_at}` (tidak mengembalikan token; lanjut panggil `/auth/login`) |
| `POST` | `/auth/login` | Tidak | Login JSON `{username, password}` → `200 {token, username}` |
| `GET` | `/moments` | Bearer | Mengambil semua moment milik user yang login (terbaru lebih dulu) |
| `POST` | `/moments` | Bearer | Membuat moment baru (`multipart/form-data`: `caption`, `mood`, `color`, `latitude`, `longitude`, `address`, `device_info`, `is_public`, `photo` opsional JPG/PNG ≤ 5 MB) → `201 Moment` |
| `GET` | `/moments/{id}` | Opsional | Detail 1 moment (publik bebas diakses, privat wajib token pemilik) |
| `PUT` | `/moments/{id}` | Bearer | Update JSON `{caption?, mood?, is_public?}` milik sendiri → `200 Moment` |
| `DELETE` | `/moments/{id}` | Bearer | Hapus moment & file fotonya milik sendiri → `200 {message, id}` |
| `GET` | `/explore?limit=20&offset=0` | Tidak | Feed moment publik dengan pagination (`limit` 1–100) beserta field `username` |

### Format Error & Keamanan

- Seluruh response non-2xx (termasuk error validasi yang dikonversi dari `422` menjadi `400`) mengembalikan format konsisten:
  ```json
  { "error": "Pesan error dalam bahasa Indonesia" }
  ```
- CORS diaktifkan untuk pengembangan mobile/web.
- Setiap `401 Unauthorized` pada endpoint terproteksi akan menghapus token lokal di aplikasi Flutter dan mengarahkan pengguna kembali ke halaman Login.

### Cara Menjalankan Backend

**Opsi 1 — Lokal (Python 3.12+):**

```bash
cd backend
python -m venv .venv
# Windows:
.venv\Scripts\activate
# macOS/Linux:
# source .venv/bin/activate

pip install -r requirements.txt
uvicorn main:app --host 0.0.0.0 --port 8000 --reload
```

**Opsi 2 — Docker Compose:**

```bash
cd backend
docker compose up -d --build
```

Dokumentasi interaktif Swagger tersedia di `http://localhost:8000/docs` (atau `https://api-capture.dev-bisa.my.id/docs`).

---

## Pemetaan Materi Pelatihan (Day 1 & Day 2)

- **Day 1 (UI, Navigasi, Lokal Storage & Device APIs):**
  - Material 3 ThemeData (Light/Dark) + `google_fonts`
  - Navigasi deklaratif `go_router` (`ShellRoute` + redirect guard)
  - Database lokal SQLite (`sqflite`) dengan arsitektur Repository + `ChangeNotifier`
  - Kamera/Galeri (`image_picker`), Accelerometer (`sensors_plus`), Info Perangkat (`device_info_plus`), Status Jaringan (`connectivity_plus`)
- **Day 2 (Networking, Auth, Peta, Keamanan & Offline Sync):**
  - REST API & Multipart Upload (`http`), Bearer Auth, error handling terstruktur
  - Sinkronisasi Offline-First dua arah (`SyncService`)
  - GPS, Reverse Geocoding Nominatim, OpenStreetMap (`flutter_map`), dan filter radius Haversine
  - Penyimpanan terenkripsi (`flutter_secure_storage`) di Private Vault
  - Automated Testing (`flutter_test` + `MockClient`)

---

## Referensi Desain (`design/`)

Seluruh acuan visual tersimpan di `design/stitch_capture_your_moment_app/`:

| Layar | Path |
| --- | --- |
| Design System | `design/stitch_capture_your_moment_app/warm_nostalgia_instant_journal/DESIGN.md` |
| Home Feed | `design/stitch_capture_your_moment_app/1._home_feed/screen.png` |
| New Moment | `design/stitch_capture_your_moment_app/2._new_moment/screen.png` |
| Moment Detail | `design/stitch_capture_your_moment_app/3._moment_detail/screen.png` |
| Moment Map | `design/stitch_capture_your_moment_app/4._moment_map/screen.png` |
| Map Filter Modal | `design/stitch_capture_your_moment_app/filter_search_modal_moment_map/screen.png` |
| Explore | `design/stitch_capture_your_moment_app/5._explore/screen.png` |
| Profile & Settings | `design/stitch_capture_your_moment_app/6._profile_settings/screen.png` |
| Private Vault | `design/stitch_capture_your_moment_app/7._private_vault/screen.png` |
