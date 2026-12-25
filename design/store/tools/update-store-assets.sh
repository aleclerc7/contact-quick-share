#!/usr/bin/env bash
# Tool 2 — Updates localized store screenshots, banners, icons, and optionally
# store listing texts (title, descriptions, subtitle, keywords) on Google Play
# Console and/or Apple App Store Connect.
#
# Usage:
#   bash design/store/tools/update-store-assets.sh --dry-run
#   bash design/store/tools/update-store-assets.sh --dry-run --update-text --release-notes
#   bash design/store/tools/update-store-assets.sh --store play --validate-only --update-text
#   bash design/store/tools/update-store-assets.sh --store play --update-text
#   bash design/store/tools/update-store-assets.sh --store apple --update-text --release-notes
#   bash design/store/tools/update-store-assets.sh --store all --text-only
#   bash design/store/tools/update-store-assets.sh --store all --langs "en-US fr-FR"

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ENV_FILE="$SCRIPT_DIR/stores.env"

if [[ -f "$ENV_FILE" ]]; then
  set -a
  # shellcheck disable=SC1090
  source "$ENV_FILE"
  set +a
fi

STORE="all"
LANGS="${STORE_LOCALES:-en-US fr-FR es-ES pt-BR de-DE it-IT nl-NL pl-PL}"
DRY_RUN=0
VALIDATE_ONLY=0
UPDATE_TEXT=0
TEXT_ONLY=0
RELEASE_NOTES=0
TRACK="internal"
VERSION_CODE=""
IOS_VERSION=""
INCLUDE_ICON=0
SKIP_IMAGES=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --store)
      STORE="$2"
      shift 2
      ;;
    --langs)
      LANGS="$2"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --validate-only)
      VALIDATE_ONLY=1
      shift
      ;;
    --update-text)
      UPDATE_TEXT=1
      shift
      ;;
    --text-only)
      UPDATE_TEXT=1
      SKIP_IMAGES=1
      TEXT_ONLY=1
      shift
      ;;
    --release-notes)
      RELEASE_NOTES=1
      shift
      ;;
    --track)
      TRACK="$2"
      shift 2
      ;;
    --version-code)
      VERSION_CODE="$2"
      shift 2
      ;;
    --ios-version)
      IOS_VERSION="$2"
      shift 2
      ;;
    --include-icon)
      INCLUDE_ICON=1
      shift
      ;;
    --skip-images)
      SKIP_IMAGES=1
      shift
      ;;
    -h|--help)
      sed -n '2,15p' "$0"
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 2
      ;;
  esac
done

case "$STORE" in
  play|apple|all) ;;
  *)
    echo "Invalid --store value: $STORE (expected play, apple, or all)" >&2
    exit 2
    ;;
esac

if [[ "$STORE" == "play" || "$STORE" == "all" ]]; then
  PLAY_ARGS=(--langs $LANGS)
  [[ "$DRY_RUN" -eq 1 ]] && PLAY_ARGS+=(--dry-run)
  [[ "$VALIDATE_ONLY" -eq 1 ]] && PLAY_ARGS+=(--validate-only)
  [[ "$UPDATE_TEXT" -eq 1 ]] && PLAY_ARGS+=(--update-text)
  [[ "$RELEASE_NOTES" -eq 1 ]] && PLAY_ARGS+=(--release-notes --track "$TRACK")
  [[ -n "$VERSION_CODE" ]] && PLAY_ARGS+=(--version-code "$VERSION_CODE")
  [[ "$INCLUDE_ICON" -eq 1 && "$TEXT_ONLY" -eq 0 ]] && PLAY_ARGS+=(--include-icon)
  [[ "$SKIP_IMAGES" -eq 1 ]] && PLAY_ARGS+=(--skip-images)

  echo "==> Google Play store assets/listing update"
  python3 "$SCRIPT_DIR/upload_google_play.py" "${PLAY_ARGS[@]}"
fi

if [[ "$STORE" == "apple" || "$STORE" == "all" ]]; then
  APPLE_ARGS=(--langs $LANGS)
  [[ "$DRY_RUN" -eq 1 ]] && APPLE_ARGS+=(--dry-run)
  [[ "$UPDATE_TEXT" -eq 1 ]] && APPLE_ARGS+=(--update-text)
  [[ "$RELEASE_NOTES" -eq 1 ]] && APPLE_ARGS+=(--release-notes)
  [[ -n "$IOS_VERSION" ]] && APPLE_ARGS+=(--version "$IOS_VERSION")
  [[ "$SKIP_IMAGES" -eq 1 ]] && APPLE_ARGS+=(--skip-screenshots)

  echo "==> Apple App Store Connect assets/listing update"
  python3 "$SCRIPT_DIR/upload_app_store.py" "${APPLE_ARGS[@]}"
fi
