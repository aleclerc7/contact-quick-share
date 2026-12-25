# Google Play Store — Contact Quick Share Guide

Everything needed to update and publish **Contact Quick Share** (`io.github.aleclerc7.contact_quick_share`) in **Google Play Console**.

---

## 1. App Identity & Release Build

- **Application ID:** `io.github.aleclerc7.contact_quick_share` (defined in `android/app/build.gradle.kts`)
- **Play Store URL:** <https://play.google.com/store/apps/details?id=io.github.aleclerc7.contact_quick_share>
- **Website:** <https://aleclerc7.github.io/contact-quick-share/>
- **Privacy Policy URL:** <https://aleclerc7.github.io/contact-quick-share/#privacy>
- **Permissions:**
  - `READ_CONTACTS` (optional, read-only) — lets users pick fields from device contacts to generate a QR code or seed a business card.

### Build Signed Bundle & APK

From `app/`:

```bash
flutter clean
flutter pub get
flutter build appbundle --release
flutter build apk --release
```

Outputs:
- `build/app/outputs/bundle/release/contact-quick-share-v<VERSION>.aab`
- `build/app/outputs/flutter-apk/contact-quick-share-v<VERSION>.apk`

---

## 2. Store Form & Data Safety Declarations

| Play Console Field | Value |
| --- | --- |
| **Category** | `Productivity` (or `Communication` / `Tools`) |
| **Free or Paid** | `Free` |
| **Ads** | **No, my app does not contain ads** |
| **App Access** | **All functionality is available without special access** (no login/account) |
| **Data Safety** | **No user data collected or shared** (100% offline, local SQLite storage only, zero analytics/tracking) |
| **Content Rating** | **Everyone / PEGI 3 / L** |

---

## 3. Supported Locales (8)

All 8 app locales are generated automatically by `design/store/tools/generate-store-assets.sh`:

`en-US`, `fr-FR`, `es-ES`, `pt-BR`, `de-DE`, `it-IT`, `nl-NL`, `pl-PL`

Release notes for every locale are maintained in [`docs/release_notes.txt`](../../docs/release_notes.txt).

---

## 4. Exact Graphic Asset Upload Map

All generated files under `design/store/google-play/` are **opaque RGB PNGs (no alpha channel)** matching Google Play specifications.

| Play Console Upload Slot | Exact Path (relative to `design/store/google-play/`) | Dimensions |
| --- | --- | --- |
| **App icon** *(all languages)* | `icon-512x512.png` | `512 × 512` |
| **Feature graphic** *(per locale)* | `<locale>/feature-graphic-1024x500.png` | `1024 × 500` |
| **Phone screenshots** *(per locale)* | `<locale>/phone/01-home.png` … `06-settings.png` (6 files) | `1080 × 1920` |
| **7-inch tablet screenshots** *(per locale)* | `<locale>/tablet-7in/01-home.png` … `06-settings.png` (6 files) | `1920 × 1080` |
| **10-inch tablet screenshots** *(per locale)* | `<locale>/tablet-10in/01-home.png` … `06-settings.png` (6 files) | `2560 × 1440` |

### Regenerating All Assets After UI or Copy Changes

From `app/`:

```bash
bash design/store/tools/generate-store-assets.sh
```

This also automatically refreshes `design/google-play/Banner.jpg` and `design/google-play/Screen {1,3,4,5,6,9}.jpg` used by `docs/index.html` and `README.md`.
