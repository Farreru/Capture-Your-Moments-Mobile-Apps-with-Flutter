# Capture Your Moment

A warm, offline-first Flutter instant journal application built with Material 3, SQLite, OpenStreetMap, and FastAPI sync.

## Setup & Run

1. **Prerequisites**: Flutter SDK (3.x stable) and an Android/iOS emulator or physical device.
2. **Install dependencies**:
   ```bash
   cd app
   flutter pub get
   ```
3. **Run the app**:
   ```bash
   flutter run
   ```
4. **Run static analysis and tests**:
   ```bash
   flutter analyze
   flutter test
   ```

## Changing the API URL

- **Default URL**: Configured in `lib/config/api_config.dart` (`https://api-capture.dev-bisa.my.id`).
- **Runtime override**: Open **Profile → Private Vault → Server URL**, enter any valid `https://` endpoint, tap **Save URL**, and verify with **Test Connection** (`GET /health`). Tap **Reset** to restore the default URL.

## Architecture

`UI (Pages & Widgets)` → `Controller (ChangeNotifier + ListenableBuilder)` → `Repository` → `AppDatabase (SQLite) / ApiService (HTTP)`

- `lib/config` — API constants & timeouts
- `lib/models` — `Moment` data model & canonical `MoodCatalog`
- `lib/data` — Singleton `AppDatabase` (`PRAGMA foreign_keys = ON`, `updated_at` index, migration plan) & repositories
- `lib/services` — `ApiService`, `SyncService`, `SecureStorageService`, `LocationService`, `DeviceInfoService`, `ConnectivityService`
- `lib/controllers` — `AuthController`, `MomentsController`, `ExploreController`, `ConnectivityController`, `ThemeController`
- `lib/pages` — Login, Home Feed, New Moment, Moment Detail, Moment Map, Explore, Profile, Diagnostics, Private Vault
- `lib/widgets` — `PolaroidCard`, `TextMomentCard`, `MoodChip`, `ConnectivityBadge`, `LocationCard`, `MenuCard`, `AppShell`, `MapFilterSheet`, state views
- `lib/theme` — Light & Dark Material 3 `ThemeData` (Plus Jakarta Sans, warm nostalgia palette)
- `lib/router` — `go_router` with `ShellRoute` and auth redirect guard

## Feature List Mapped to Training Materials

### Day 1 — UI, Navigation, Local Persistence & Device APIs
- **Material 3 Theme & Design System**: Light (`#FFF9F6` / `#FF6B5B` / `#1E2A44` / `#2EC4B6`) and Dark (`#121824` / `#1A2234` / `#FF8A7C`) themes with `google_fonts` (Plus Jakarta Sans) and system-aware dark mode toggle.
- **Declarative Navigation (`go_router`)**: `ShellRoute` with 4 tabs (Home, Map, Explore, Profile) + center-docked 64px coral Capture FAB, plus auth redirect guard.
- **Local Database (`sqflite`)**: Offline-first CRUD on `moments` with `PRAGMA foreign_keys = ON`, `idx_moments_updated_at`, and `onUpgrade` hook.
- **Camera & Gallery (`image_picker`)**: 4:5 Polaroid photo capture with `imageQuality: 80` and `maxWidth: 1600`, plus 6-color quote card mode.
- **Sensors & Device Diagnostics**: Live accelerometer stability bar (`sensors_plus`), Device Info (`device_info_plus`), and live Network Status (`connectivity_plus`).

### Day 2 — Networking, Auth, Maps, Security & Offline Sync
- **REST API & Authentication (`http`)**: Register + auto-login, Bearer token auth, `multipart/form-data` photo upload, Indonesian error mapping (`{"error": ...}`), 401 auto-logout, HTTPS-only guard, and timeouts.
- **Offline-First Sync (`SyncService`)**: Local-first create/edit/delete, automatic push/pull merge by `serverId` on app start, after login, on pull-to-refresh, and on offline → online reconnection.
- **Location & Maps (`geolocator`, `flutter_map`, `latlong2`)**: GPS position + Nominatim reverse geocoding, interactive OpenStreetMap with custom pins, pulsing user marker, live tracking (`distanceFilter: 10`), and Haversine radius/mood/medium/timeframe filter sheet.
- **Community Explore**: Paginated 2-column masonry feed (`GET /explore?limit=20&offset=0`) with local search/mood filtering and offline fallback card.
- **Secure Storage (`flutter_secure_storage`)**: Encrypted auth token, masked Vault PIN/token (`••••a9f2`), and custom HTTPS server URL with live `GET /health` tester.
- **Automated Tests (`flutter_test`, `MockClient`)**: Unit tests (Haversine, validators, moods, `Moment` serialization, stability, token masking), `ApiService` mock tests, and widget tests.

## Design Reference Screenshots

Reference UI screens live in `../design/stitch_capture_your_moment_app/`:

| Screen | Reference |
| --- | --- |
| Home Feed | `../design/stitch_capture_your_moment_app/1._home_feed/screen.png` |
| New Moment | `../design/stitch_capture_your_moment_app/2._new_moment/screen.png` |
| Moment Detail | `../design/stitch_capture_your_moment_app/3._moment_detail/screen.png` |
| Moment Map | `../design/stitch_capture_your_moment_app/4._moment_map/screen.png` |
| Filter & Search Modal | `../design/stitch_capture_your_moment_app/filter_search_modal_moment_map/screen.png` |
| Explore | `../design/stitch_capture_your_moment_app/5._explore/screen.png` |
| Profile & Settings | `../design/stitch_capture_your_moment_app/6._profile_settings/screen.png` |
| Private Vault | `../design/stitch_capture_your_moment_app/7._private_vault/screen.png` |
