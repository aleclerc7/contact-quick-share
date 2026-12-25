#!/usr/bin/env bash
# Builds Android release artifacts (universal APK and Google Play AAB).
# Run from repo root: bash tool/release/package-android.sh

set -euo pipefail

if [[ "$(uname -s)" != "Linux" ]]; then
  echo "package-android.sh must run on Linux (got $(uname -s))." >&2
  exit 1
fi

APK_ONLY=0
AAB_ONLY=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --apk-only)
      APK_ONLY=1
      shift
      ;;
    --aab-only)
      AAB_ONLY=1
      shift
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 1
      ;;
  esac
done

if [[ "$APK_ONLY" -eq 1 && "$AAB_ONLY" -eq 1 ]]; then
  echo "Use at most one of --apk-only and --aab-only." >&2
  exit 1
fi

BUILD_APK=1
BUILD_AAB=1
if [[ "$APK_ONLY" -eq 1 ]]; then
  BUILD_AAB=0
fi
if [[ "$AAB_ONLY" -eq 1 ]]; then
  BUILD_APK=0
fi

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$REPO_ROOT"

version="$(grep -E '^version:' pubspec.yaml | head -1 | sed 's/^version:[[:space:]]*//' | tr -d '\r' | sed 's/[[:space:]]*$//')"
if [[ -z "$version" ]]; then
  echo "Could not read version from pubspec.yaml." >&2
  exit 1
fi
version_tag="${version%%+*}"
play_version_name="${version_tag%%-*}"
if [[ ! "$play_version_name" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Android version name must be MAJOR.MINOR.PATCH (got ${play_version_name})." >&2
  exit 1
fi

resolve_flutter() {
  if [[ -n "${FLUTTER_ROOT:-}" && -x "${FLUTTER_ROOT}/bin/flutter" ]]; then
    echo "${FLUTTER_ROOT}/bin/flutter"
    return
  fi
  if command -v flutter >/dev/null 2>&1; then
    command -v flutter
    return
  fi
  local candidate
  for candidate in \
    "${HOME}/.local/share/sdk/flutter/bin/flutter" \
    "${HOME}/src/sdk/flutter/flutter/bin/flutter" \
    "${HOME}/develop/flutter/bin/flutter"
  do
    if [[ -x "$candidate" ]]; then
      echo "$candidate"
      return
    fi
  done
  echo "flutter not found. Add it to PATH, or set FLUTTER_ROOT." >&2
  exit 1
}

flutter_bin="$(resolve_flutter)"
export PATH="$(dirname "$flutter_bin"):${PATH}"

is_ci() {
  [[ "${CI:-}" == "true" || "${GITHUB_ACTIONS:-}" == "true" || "${GITEA_ACTIONS:-}" == "true" ]]
}

keystore_temp=""
cleanup_keystore() {
  if [[ -n "$keystore_temp" && -f "$keystore_temp" ]]; then
    rm -f "$keystore_temp"
  fi
}
trap cleanup_keystore EXIT

if [[ -n "${ANDROID_KEYSTORE_BASE64:-}" ]]; then
  keystore_temp="$(mktemp)"
  chmod 600 "$keystore_temp"
  printf '%s' "$ANDROID_KEYSTORE_BASE64" | tr -d '[:space:]' | base64 -d >"$keystore_temp"
  export ANDROID_KEYSTORE_PATH="$keystore_temp"
elif [[ -z "${ANDROID_KEYSTORE_PATH:-}" ]]; then
  if [[ -f "${HOME}/.config/contact-quick-share/android-signing.env" ]]; then
    set -a
    # shellcheck source=/dev/null
    source "${HOME}/.config/contact-quick-share/android-signing.env"
    set +a
  fi
  if [[ -z "${ANDROID_KEYSTORE_PATH:-}" && -f android/key.properties ]]; then
    ANDROID_KEYSTORE_PATH="$(grep -E '^storeFile=' android/key.properties | head -1 | cut -d= -f2- | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' || true)"
    if [[ -n "${ANDROID_KEYSTORE_PATH:-}" && "${ANDROID_KEYSTORE_PATH}" != /* ]]; then
      ANDROID_KEYSTORE_PATH="${REPO_ROOT}/android/${ANDROID_KEYSTORE_PATH}"
    fi
    export ANDROID_KEYSTORE_PATH
    if [[ -z "${ANDROID_KEYSTORE_PASSWORD:-}" ]]; then
      ANDROID_KEYSTORE_PASSWORD="$(grep -E '^storePassword=' android/key.properties | head -1 | cut -d= -f2- | tr -d '\r' || true)"
      export ANDROID_KEYSTORE_PASSWORD
    fi
    if [[ -z "${ANDROID_KEY_ALIAS:-}" ]]; then
      ANDROID_KEY_ALIAS="$(grep -E '^keyAlias=' android/key.properties | head -1 | cut -d= -f2- | tr -d '\r' || true)"
      export ANDROID_KEY_ALIAS
    fi
    if [[ -z "${ANDROID_KEY_PASSWORD:-}" ]]; then
      ANDROID_KEY_PASSWORD="$(grep -E '^keyPassword=' android/key.properties | head -1 | cut -d= -f2- | tr -d '\r' || true)"
      export ANDROID_KEY_PASSWORD
    fi
  fi
fi

if is_ci; then
  missing=()
  [[ -z "${ANDROID_KEYSTORE_PATH:-}" ]] && missing+=(ANDROID_KEYSTORE_PATH)
  [[ -z "${ANDROID_KEYSTORE_PASSWORD:-}" ]] && missing+=(ANDROID_KEYSTORE_PASSWORD)
  [[ -z "${ANDROID_KEY_ALIAS:-}" ]] && missing+=(ANDROID_KEY_ALIAS)
  [[ -z "${ANDROID_KEY_PASSWORD:-}" ]] && missing+=(ANDROID_KEY_PASSWORD)
  if ((${#missing[@]} > 0)); then
    echo "Missing Android signing inputs in CI: ${missing[*]}" >&2
    exit 1
  fi
  if [[ ! -s "${ANDROID_KEYSTORE_PATH}" ]]; then
    echo "Android keystore file is missing or empty: ${ANDROID_KEYSTORE_PATH}" >&2
    exit 1
  fi
fi

out_dir="dist/android/${version_tag}"
rm -rf "$out_dir"
mkdir -p "$out_dir"

if [[ "$BUILD_APK" -eq 1 ]]; then
  "$flutter_bin" build apk --release
  apk_source="build/app/outputs/apk/release/contact-quick-share-v${version_tag}.apk"
  if [[ ! -f "$apk_source" ]]; then
    apk_source="build/app/outputs/flutter-apk/app-release.apk"
  fi
  if [[ ! -f "$apk_source" ]]; then
    echo "Built APK not found under build/app/outputs." >&2
    exit 1
  fi
  cp -f "$apk_source" "${out_dir}/contact-quick-share-v${version_tag}.apk"
fi

if [[ "$BUILD_AAB" -eq 1 ]]; then
  "$flutter_bin" build appbundle --release --build-name="${play_version_name}"
  aab_source="build/app/outputs/bundle/release/contact-quick-share-v${play_version_name}.aab"
  if [[ ! -f "$aab_source" ]]; then
    aab_source="build/app/outputs/bundle/release/app-release.aab"
  fi
  if [[ ! -f "$aab_source" ]]; then
    echo "Built AAB not found under build/app/outputs/bundle/release." >&2
    exit 1
  fi
  cp -f "$aab_source" "${out_dir}/contact-quick-share-v${version_tag}.aab"
fi

echo "Android artifacts in ${out_dir}"
