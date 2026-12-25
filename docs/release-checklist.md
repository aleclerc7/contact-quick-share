# Release Checklist & Automation Map — Contact Quick Share

**Version source of truth:** `pubspec.yaml` (`MAJOR.MINOR.PATCH+BUILD`). Android and iOS pick it up automatically.

## Overview of the Release Tools

| Step | Tool | Purpose |
| --- | --- | --- |
| **0. Bump version** | `dart run tool/release/bump_version.dart patch` *(or `minor` / `major` / `build` / `X.Y.Z+B`)* | Updates `pubspec.yaml` and **always** increments `+BUILD` so Google Play never rejects a duplicate `versionCode` |
| 1. Generate graphics | `bash design/store/tools/generate-store-assets.sh` | Headless Flutter captures (8 locales × 4 sizes) → store PNGs, `Banner.jpg`, `Screen *.jpg`, and `docs/assets/images/` |
| 2. Build binaries (CI) | Gitea **Actions → Mobile release** | Builds signed Android `.apk` / `.aab` (`al2020`) and iOS `.ipa` (`macos-arm64`) — see [`docs/gitea-release.md`](gitea-release.md) |
| 3. Upload test build | Gitea **Actions → Deploy test builds** *(or `bash tool/release/upload-test-build.sh`)* | Downloads Gitea artifacts → uploads `.aab` to Google Play **internal** track (with `release_notes.txt`) and `.ipa` to **TestFlight** (runs `xcrun altool` automatically on `macos-arm64`) |
| 4. Update store page | `bash design/store/tools/update-store-assets.sh` | Uploads localized screenshots/banners/icons to Play & App Store, and **optionally** localized titles/descriptions (`--update-text` / `--text-only`) from [`store-listings.json`](../design/store/store-listings.json) |
| 5. Publish code to GitHub | `bash ../publish-public.sh` | Flattens Gitea `main` into a single public commit in `../app-public` (no private history), tags `vX.Y.Z`, and optionally pushes with `--push` |

> **One-time API setup:** see [`design/store/UPLOAD_API_SETUP.md`](../design/store/UPLOAD_API_SETUP.md). Credentials live in `design/store/tools/stores.env` (gitignored) and `~/.config/play-store-publisher/`.

## Where to Edit Store & Marketing Text

| Text | File | Used by |
| --- | --- | --- |
| **Store listing copy** *(title, short desc / subtitle, promo text, keywords, full description — 8 locales)* | [`design/store/store-listings.json`](../design/store/store-listings.json) | `update-store-assets.sh --update-text` (or `--text-only`) |
| **What’s New / Release notes** *(8 locales, max 500 chars for Play)* | [`docs/release_notes.txt`](release_notes.txt) | `upload-test-build.sh` / **Deploy test builds** and `update-store-assets.sh --release-notes` |
| **Screenshot slide headlines & banner copy** *(8 locales)* | [`design/store/store-copy.json`](../design/store/store-copy.json) | `generate-store-assets.sh` |
| **Changelog** *(GitHub Release notes)* | [`CHANGELOG.md`](../CHANGELOG.md) | GitHub Release |

---

## Step-by-Step Release Checklist

### 1. Quality gate & version bump

- [ ] `flutter analyze` and `flutter test`
- [ ] Bump version (always increments `+BUILD`):
  ```bash
  dart run tool/release/bump_version.dart patch   # or minor / major / build / X.Y.Z+B
  ```
- [ ] Update [`CHANGELOG.md`](../CHANGELOG.md) (dated section + compare footer links)
- [ ] Update [`docs/release_notes.txt`](release_notes.txt) for **all 8 locales** (`<en-US>`, `<de-DE>`, `<es-ES>`, `<fr-FR>`, `<it-IT>`, `<nl-NL>`, `<pl-PL>`, `<pt-BR>`) — max 500 chars each
- [ ] Commit and push `main` to Gitea

### 2. Regenerate store & website assets *(only if UI or copy changed)*

```bash
bash design/store/tools/generate-store-assets.sh
```

- Commits updated `design/google-play/Banner.jpg`, `Screen *.jpg`, and `docs/assets/images/` if changed.

### 3. Build signed binaries on Gitea Actions

- [ ] Gitea → **Actions → Mobile release → Run workflow** on `main`
- [ ] Wait for `package-android` and `package-ios` to succeed
- [ ] Note the **Run ID** from the URL (`.../actions/runs/<RUN_ID>`)

### 4. Upload test builds (Play Internal & TestFlight)

**Recommended (Gitea Actions — handles both Android and iOS automatically):**

- [ ] Gitea → **Actions → Deploy test builds → Run workflow** → paste `<RUN_ID>`, choose `all` (see [`docs/gitea-release.md`](gitea-release.md)).

**Local CLI fallback:**

```bash
# Dry-run first (no download, no upload)
bash tool/release/upload-test-build.sh --dry-run --run-id <RUN_ID>

# Upload Android .aab to Play Internal Testing (with all 8 release_notes.txt locales)
bash tool/release/upload-test-build.sh --run-id <RUN_ID> --store play

# Download iOS .ipa (and auto-upload to TestFlight on macOS, or print exact Mac command on Linux)
bash tool/release/upload-test-build.sh --run-id <RUN_ID> --store apple
```

*(Need a `--validate-only` check on Play first? Add `--validate-only`.)*

### 5. Update store screenshots / descriptions *(when UI or listing text changed)*

```bash
# Local dry-run (checks every PNG, char limit, and release note)
bash design/store/tools/update-store-assets.sh --dry-run --update-text --release-notes

# Upload graphics only (leaves existing store text untouched)
bash design/store/tools/update-store-assets.sh --store all

# Upload graphics + localized descriptions/titles/keywords from store-listings.json
bash design/store/tools/update-store-assets.sh --store all --update-text

# Update ONLY store listing texts (without re-uploading screenshots)
bash design/store/tools/update-store-assets.sh --store all --text-only
```

### 6. Promote & publish to GitHub

- [ ] Test the build from **Play Internal Testing** / **TestFlight**, then promote to Production in 1 click in Play Console / App Store Connect (Play automatically carries over the 8 translated release notes).
- [ ] Push flattened public source commit & tag to GitHub (from workspace root, one level above `app/`):
  ```bash
  cd ..
  ./publish-public.sh --dry-run
  ./publish-public.sh -v <X.Y.Z> -m "Release <X.Y.Z> — <short summary>"
  # Review, then push:
  git -C app-public push origin main v<X.Y.Z>
  ```
- [ ] Create GitHub Release for `v<X.Y.Z>` (paste notes from `CHANGELOG.md` and attach `dist/gitea/<RUN_ID>/android/contact-quick-share-v<X.Y.Z>.apk`).

---

## AI / automation hint

When asking an agent for “a release” or “version bump”, say: **follow `docs/release-checklist.md`**.
