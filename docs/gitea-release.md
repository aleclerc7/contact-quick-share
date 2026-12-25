# Gitea mobile release build

Compiles one already-pushed commit on the `al2020` (Android) and `macos-arm64` (iOS) Gitea Actions runners and uploads the signed release artifacts to the Actions run. It does not create a git tag or upload directly to Google Play or App Store Connect.

## Runners

The workflow [`.gitea/workflows/mobile-release.yml`](../.gitea/workflows/mobile-release.yml) uses the same runner labels as `BibleIndex/app`:

- `al2020` — Linux runner for `package-android`
- `macos-arm64` — macOS runner for `package-ios` (login keychain must be unlocked and contain the **Apple Distribution** certificate)

Make sure **Actions** are enabled on the repository and that both runners are registered at instance level or visible to this repository.

## Android signing secrets

The `package-android` job runs [`tool/release/package-android.sh`](../tool/release/package-android.sh) and produces:

- `dist/android/<version>/contact-quick-share-v<version>.apk`
- `dist/android/<version>/contact-quick-share-v<version>.aab`

Define these four Gitea **Actions → Secrets**:

- `ANDROID_KEYSTORE_BASE64` — single-line Base64 encoding of `android/contact-quick-share-keystore.jks`
- `ANDROID_KEYSTORE_PASSWORD` — `storePassword` from `android/key.properties`
- `ANDROID_KEY_ALIAS` — `keyAlias` from `android/key.properties` (`contact-quick-share`)
- `ANDROID_KEY_PASSWORD` — `keyPassword` from `android/key.properties`

Generate the Base64 string on Linux:

```bash
base64 -w 0 android/contact-quick-share-keystore.jks
```

On macOS:

```bash
base64 -i android/contact-quick-share-keystore.jks | tr -d '\n'
```

For a local build on Linux without CI, copy [`tool/release/android-signing.env.example`](../tool/release/android-signing.env.example) to `~/.config/contact-quick-share/android-signing.env` (`chmod 600`) or keep `android/key.properties` + the `.jks` file in `android/`.

## iOS App Store provisioning profile

The `package-ios` job runs [`tool/release/package-ios.sh`](../tool/release/package-ios.sh) and exports a signed App Store IPA (`dist/ios/<version>/contact-quick-share-v<version>.ipa`).

Create the profile once in [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/profiles/list):

1. **Profiles → + → App Store Connect**
2. Select App ID `io.github.aleclerc7.contactquickshare` (Team `T2257J2PN6`).
3. Select the **Apple Distribution** certificate installed in the Mac runner's login keychain.
4. Download the `.mobileprovision` file (do not commit it).

Encode it on macOS:

```bash
base64 -i /path/to/profile.mobileprovision | tr -d '\n'
```

Or on Linux:

```bash
base64 -w 0 /path/to/profile.mobileprovision
```

Define this Gitea **Actions → Secret**:

- `APPLE_IOS_PROVISIONPROFILE_BASE64`

[`tool/release/ios-app-store-profile.sh`](../tool/release/ios-app-store-profile.sh) rejects Development or Ad Hoc profiles, expired profiles, or mismatched Team ID / Bundle ID, and installs the profile temporarily for the archive/export step only.

For a local build on macOS, the script accepts `APPLE_IOS_PROVISIONPROFILE_BASE64`, `APPLE_IOS_PROVISIONPROFILE_PATH`, or `~/.config/contact-quick-share/ios-app-store.mobileprovision`.

## Run

1. Commit and push the branch you want to build (usually `main`).
2. In Gitea: **Actions → Mobile release → Run workflow** and select the branch.
3. Wait for both `package-android` and `package-ios` jobs to turn green.
4. Download the artifacts (kept for 14 days):

| Artifact | Files |
|---|---|
| `android` | `contact-quick-share-v<version>.apk`, `contact-quick-share-v<version>.aab` |
| `ios` | `contact-quick-share-v<version>.ipa` |

5. Smoke-test the builds, then upload:
   - Android `.aab` to Google Play Console (and `.apk` to GitHub/Gitea Release if desired).
   - iOS `.ipa` to App Store Connect / TestFlight with **Transporter** or `xcrun altool --upload-app --type ios -f <file>.ipa --apiKey <KEY_ID> --apiIssuer <ISSUER_ID>`.

## Deploy test builds workflow (Play Internal & TestFlight)

After **Mobile release** turns green, you can upload both builds directly from Gitea (no manual CLI on Linux or Mac) using [`.gitea/workflows/deploy-test-builds.yml`](../.gitea/workflows/deploy-test-builds.yml):

1. Add these Gitea **Actions → Secrets** (one time):
   - `RELEASE_API_TOKEN` — Gitea token with read access to Actions artifacts
   - `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` — full contents of `cqs-play-uploader.json`
   - `APP_STORE_KEY_ID` — App Store Connect API Key ID
   - `APP_STORE_ISSUER_ID` — App Store Connect Issuer ID (UUID)
   - `APP_STORE_PRIVATE_KEY_P8` — full contents of `AuthKey_<KEY_ID>.p8`
2. Go to **Actions → Deploy test builds → Run workflow**.
3. Paste the **Mobile release** `run_id` and choose `all`, `android`, or `ios`.
   - `deploy-android` (`al2020`) uploads `.aab` + all 8 `docs/release_notes.txt` locales to **Google Play Internal Testing** (never production).
   - `deploy-ios` (`macos-arm64`) uploads `.ipa` to **Apple TestFlight** via `xcrun altool`.

## Local fallback commands

```bash
# Android (Linux)
bash tool/release/package-android.sh
bash tool/release/package-android.sh --apk-only
bash tool/release/package-android.sh --aab-only

# iOS (macOS)
bash tool/release/package-ios.sh
```
