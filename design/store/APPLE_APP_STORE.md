# Apple App Store — Contact Quick Share Guide

Everything needed to update and submit **Contact Quick Share** (App Store ID `6761440217`) in **App Store Connect** (iPhone & iPad Universal).

---

## 1. App Identity & iOS Build Preflight

- **App Store URL:** <https://apps.apple.com/app/id6761440217>
- **Website / Support / Marketing URL:** <https://aleclerc7.github.io/contact-quick-share/>
- **Privacy Policy URL:** <https://aleclerc7.github.io/contact-quick-share/#privacy>
- **Export Compliance:** `ITSAppUsesNonExemptEncryption = false` (already set in `ios/Runner/Info.plist`)
- **App Privacy:** **Data Not Collected** (100% offline, local SQLite storage only, zero analytics/ads)

### Clean & Archive IPA

Never skip `flutter clean` after running on an iOS Simulator (prevents simulator slices from failing App Store validation):

```bash
flutter clean
flutter pub get
flutter build ipa --release
```

---

## 2. Supported Locales (8)

All 8 app locales are generated automatically by `design/store/tools/generate-store-assets.sh`:

`en-US`, `fr-FR`, `es-ES`, `pt-BR`, `de-DE`, `it-IT`, `nl-NL`, `pl-PL`

Release notes for every locale are maintained in [`docs/release_notes.txt`](../../docs/release_notes.txt).

---

## 3. Exact Graphic Asset Upload Map

All generated files under `design/store/apple-app-store/` are **opaque RGB PNGs with no alpha channel** (App Store Connect compliant). App Store Connect automatically scales iPhone 6.9" and iPad 13" screenshots to smaller screen sizes.

| App Store Connect Slot | Exact Path (relative to `design/store/apple-app-store/`) | Dimensions |
| --- | --- | --- |
| **Opaque App Icon** *(marketing / Xcode)* | `icon-1024x1024.png` | `1024 × 1024` |
| **iPhone 6.9" Display** *(per locale)* | `<locale>/iphone-6.9/01-home.png` … `06-settings.png` (6 files) | `1320 × 2868` |
| **iPad 13" Display** *(per locale)* | `<locale>/ipad-13/01-home.png` … `06-settings.png` (6 files) | `2752 × 2064` |

### Regenerating All Assets After UI or Copy Changes

From `app/`:

```bash
bash design/store/tools/generate-store-assets.sh
```
