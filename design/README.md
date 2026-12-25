# Contact Quick Share — Design & Store Assets

All design sources, app icons, store listings, and automated store/website graphic generators live under `design/`.

> Design assets are licensed under [CC BY-SA 4.0](LICENSE-design.md).

## Layout

| Path | Purpose |
| --- | --- |
| `icons/` | Master app icon (`icon.af`, `icon.png`) used by `flutter_launcher_icons` and store icon generation. |
| `google-play/` | Auto-synced English banner (`Banner.jpg`) and 6 clean full-bleed phone screenshots (`Screen 1.jpg`, `Screen 3.jpg`, `Screen 4.jpg`, `Screen 5.jpg`, `Screen 6.jpg`, `Screen 9.jpg`) referenced by `docs/index.html` and `README.md`. |
| `../docs/assets/images/` | Dedicated harmonized GitHub Pages web kit (`og-banner.jpg`, `icon.png`, `hero-*.webp`, `shot-*.webp` in exact `9:13.5`, and `showcase-devices.webp`). |
| `store/` | Automated multi-locale store graphics pipeline, localized copy (`store-copy.json`), store guides (`GOOGLE_PLAY.md`, `APPLE_APP_STORE.md`), and generated Google Play / Apple App Store deliverables (`store/google-play/`, `store/apple-app-store/`). |

## Regenerating All Store & Website Graphics

From the `app/` directory:

```bash
bash design/store/tools/generate-store-assets.sh
```

Useful options:

```bash
# Regenerate only specific locales or form factors
bash design/store/tools/generate-store-assets.sh --langs "en fr" --targets "phone tablet10"

# Re-composite from existing raw captures (after editing store-copy.json or styles)
bash design/store/tools/generate-store-assets.sh --skip-capture

# Rebuild only Google Play Feature Graphics (+ Banner.jpg)
bash design/store/tools/generate-store-assets.sh --feature-graphic-only

# Verify dimensions, RGB (no alpha), and size limits without regenerating
bash design/store/tools/generate-store-assets.sh --verify-only
```

### How It Works

1. **Headless Flutter capture** (`tool/store/capture_mobile_store_test.dart`): renders the real Contact Quick Share screens with localized seed business cards, contacts, and settings across `phone`, `tablet7`, `tablet10`, and `ipad` viewports into `design/store/.build/raw/` (gitignored).
2. **Python Pillow compositor & verifier** (`design/store/tools/build_store_assets.py`): wraps each capture in a crisp supersampled device frame with status bar and soft studio backdrop, adds localized headlines from `design/store/store-copy.json`, builds opaque RGB store icons and `1024×500` Feature Graphics, syncs `design/google-play/Banner.jpg` & clean `Screen *.jpg` for the current website and `README.md`, and verifies every output file against Google Play and App Store specifications.
3. **GitHub Pages web kit** (`design/store/tools/build_web_assets.py`): generates lightweight WebP/JPG assets harmonized with `docs/assets/css/style.css` into `docs/assets/images/` (`og-banner.jpg` `1200×630`, clean `hero-*.webp`, exact `9:13.5` studio-framed `shot-*.webp`, and a `1600×900` tablet+phone `showcase-devices.webp`).
