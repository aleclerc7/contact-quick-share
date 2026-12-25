#!/usr/bin/env bash
# Regenerates all Google Play, Apple App Store, and website/README graphic assets
# for Contact Quick Share without modifying lib/.
#
# Usage:
#   bash design/store/tools/generate-store-assets.sh
#   bash design/store/tools/generate-store-assets.sh --langs "en fr" --targets "phone tablet10"
#   bash design/store/tools/generate-store-assets.sh --skip-capture
#   bash design/store/tools/generate-store-assets.sh --feature-graphic-only
#   bash design/store/tools/generate-store-assets.sh --no-sync-web
#   bash design/store/tools/generate-store-assets.sh --verify-only

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
STORE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
DESIGN_DIR="$(cd "$STORE_DIR/.." && pwd)"
APP_DIR="$(cd "$DESIGN_DIR/.." && pwd)"

LANGS="en fr es pt de it nl pl"
TARGETS="phone tablet7 tablet10 ipad"
SKIP_CAPTURE=0
VERIFY_ONLY=0
FEATURE_GRAPHIC_ONLY=0
NO_SYNC_WEB=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --langs)
      LANGS="$2"
      shift 2
      ;;
    --targets)
      TARGETS="$2"
      shift 2
      ;;
    --skip-capture)
      SKIP_CAPTURE=1
      shift
      ;;
    --feature-graphic-only)
      FEATURE_GRAPHIC_ONLY=1
      SKIP_CAPTURE=1
      shift
      ;;
    --no-sync-web)
      NO_SYNC_WEB=1
      shift
      ;;
    --verify-only)
      VERIFY_ONLY=1
      shift
      ;;
    -h|--help)
      sed -n '2,13p' "$0"
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 2
      ;;
  esac
done

map_store_locales() {
  local out=()
  for code in $1; do
    case "$code" in
      en|en-US) out+=("en-US") ;;
      fr|fr-FR) out+=("fr-FR") ;;
      es|es-ES) out+=("es-ES") ;;
      pt|pt-BR) out+=("pt-BR") ;;
      de|de-DE) out+=("de-DE") ;;
      it|it-IT) out+=("it-IT") ;;
      nl|nl-NL) out+=("nl-NL") ;;
      pl|pl-PL) out+=("pl-PL") ;;
      *)
        echo "Unsupported locale: $code" >&2
        exit 2
        ;;
    esac
  done
  printf '%s\n' "${out[*]}"
}

map_capture_langs() {
  local out=()
  for code in $1; do
    case "$code" in
      en|en-US) out+=("en") ;;
      fr|fr-FR) out+=("fr") ;;
      es|es-ES) out+=("es") ;;
      pt|pt-BR) out+=("pt") ;;
      de|de-DE) out+=("de") ;;
      it|it-IT) out+=("it") ;;
      nl|nl-NL) out+=("nl") ;;
      pl|pl-PL) out+=("pl") ;;
      *)
        echo "Unsupported locale: $code" >&2
        exit 2
        ;;
    esac
  done
  printf '%s\n' "${out[*]}"
}

STORE_LOCALES="$(map_store_locales "$LANGS")"
CAPTURE_LANGS="$(map_capture_langs "$LANGS")"

EXTRA_ARGS=()
if [[ "$NO_SYNC_WEB" -eq 1 ]]; then
  EXTRA_ARGS+=(--no-sync-web)
fi

if [[ "$VERIFY_ONLY" -eq 1 ]]; then
  # shellcheck disable=SC2086
  python3 "$SCRIPT_DIR/build_store_assets.py" \
    --langs $STORE_LOCALES \
    --targets $TARGETS \
    "${EXTRA_ARGS[@]}" \
    --verify-only
  exit 0
fi

if [[ "$SKIP_CAPTURE" -eq 0 ]]; then
  FLUTTER_BIN="${FLUTTER_BIN:-$(command -v flutter || true)}"
  if [[ -z "$FLUTTER_BIN" && -x "$HOME/.local/share/sdk/flutter/bin/flutter" ]]; then
    FLUTTER_BIN="$HOME/.local/share/sdk/flutter/bin/flutter"
  fi
  if [[ -z "$FLUTTER_BIN" ]]; then
    echo "Could not find flutter binary on PATH or ~/.local/share/sdk/flutter/bin/flutter" >&2
    exit 1
  fi

  echo "==> Capturing raw mobile & tablet screenshots (langs: $CAPTURE_LANGS; targets: $TARGETS)"
  (
    cd "$APP_DIR"
    STORE_CAPTURE_OUT="$STORE_DIR/.build/raw" \
    STORE_CAPTURE_LANGS="$CAPTURE_LANGS" \
    STORE_CAPTURE_TARGETS="$TARGETS" \
      "$FLUTTER_BIN" test tool/store/capture_mobile_store_test.dart
  )
fi

echo "==> Compositing & verifying Google Play, Apple App Store, and web assets"
if [[ "$FEATURE_GRAPHIC_ONLY" -eq 1 ]]; then
  EXTRA_ARGS+=(--feature-graphic-only)
fi
# shellcheck disable=SC2086
python3 "$SCRIPT_DIR/build_store_assets.py" \
  --langs $STORE_LOCALES \
  --targets $TARGETS \
  "${EXTRA_ARGS[@]}" \
  --verify

if [[ "$NO_SYNC_WEB" -eq 0 && "$FEATURE_GRAPHIC_ONLY" -eq 0 && " $STORE_LOCALES " == *" en-US "* && " $TARGETS " == *" phone "* ]]; then
  echo "==> Generating harmonized GitHub Pages images (docs/assets/images/)"
  python3 "$SCRIPT_DIR/build_web_assets.py"
fi
