# Automated Store Upload Setup (Google Play & App Store Connect APIs)

No Ruby or Fastlane needed — the upload scripts use Python and the official store APIs directly (`google-api-python-client`, `google-auth`, `PyJWT`, `cryptography`, `requests`, all already installed on this machine).

---

## 1. Create Local Config File (One Time)

Copy the template to `stores.env` (gitignored so secrets are never committed):

```bash
cp design/store/tools/stores.env.example design/store/tools/stores.env
```

Store your downloaded key files **outside** the git repo (for example under `~/.config/contact-quick-share/` with `chmod 600`).

---

## 2. Google Play Developer Publishing API (5 min, one time)

1. Open [Google Cloud Console](https://console.cloud.google.com/) and select/create a project (e.g. `contact-quick-share-play`).
2. Enable the **Google Play Android Developer API** (`androidpublisher.googleapis.com`).
3. Go to **IAM & Admin → Service Accounts** → **Create service account** (e.g. `play-uploader`).
4. Open the created service account → **Keys → Add key → Create new key → JSON**, and save it as:
   `~/.config/contact-quick-share/play-service-account.json` (`chmod 600`).
5. Copy the service account email (`...@...iam.gserviceaccount.com`).
6. In [Google Play Console](https://play.google.com/console) → **Users and permissions → Invite new users**:
   - Paste the service account email.
   - Grant access to **Contact Quick Share** with **Manage store presence** (and **Release to production / testing tracks** if uploading release notes).
   - Click **Invite user**.
7. Put the JSON path in `design/store/tools/stores.env` (`GOOGLE_PLAY_SERVICE_ACCOUNT_JSON=...`).

> Note: Google Play API can only attach images to locales whose store listing text (title, short description, full description) has already been created once in Play Console.

---

## 3. Apple App Store Connect API (3 min, one time)

1. Open [App Store Connect](https://appstoreconnect.apple.com) → **Users and Access → Integrations → App Store Connect API**.
2. Click **+** (Generate API Key):
   - **Name:** `Contact Quick Share Uploader`
   - **Access:** **App Manager**
3. Download the `.p8` file (Apple only shows it **once!**) and save it as:
   `~/.config/contact-quick-share/AuthKey_<KEY_ID>.p8` (`chmod 600`).
4. Copy the **Issuer ID** and **Key ID** shown at the top of the page.
5. Put `APP_STORE_KEY_ID`, `APP_STORE_ISSUER_ID`, and `APP_STORE_PRIVATE_KEY_PATH` in `design/store/tools/stores.env`.

> Bonus: `upload_app_store.py` automatically creates any missing iOS version localizations (with exact Apple locale codes like `it` and `pl`), so you don't have to add the 8 languages manually!

---

## 4. Daily Release Commands

From `app/`:

```bash
# Tool 1 — Regenerate all localized store graphics + website/README assets
bash design/store/tools/generate-store-assets.sh

# Tool 2 — Update store screenshots/banners (+ optional descriptions via --update-text / --text-only)
bash design/store/tools/update-store-assets.sh --dry-run --update-text --release-notes
bash design/store/tools/update-store-assets.sh --store play --validate-only
bash design/store/tools/update-store-assets.sh --store all --update-text

# Tool 3 — Fetch Gitea Actions Mobile release builds & upload to Play Internal / TestFlight
bash tool/release/upload-test-build.sh --dry-run --run-id <RUN_ID>
bash tool/release/upload-test-build.sh --run-id <RUN_ID> --store play
bash tool/release/upload-test-build.sh --run-id <RUN_ID> --store apple
```

*(Note: to let Tool 3 download Gitea artifacts automatically, add a read-only Actions `GITEA_TOKEN` to `design/store/tools/stores.env`. For full release order, including GitHub flattening via `../publish-public.sh`, see [`docs/release-checklist.md`](../../docs/release-checklist.md).)*
