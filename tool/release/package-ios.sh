#!/usr/bin/env bash
# Builds the signed iOS App Store IPA for upload via Transporter or xcrun altool.
# Signing is always required (no unsigned path).
# Run from repo root: bash tool/release/package-ios.sh

set -euo pipefail

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "package-ios.sh must run on macOS (got $(uname -s))." >&2
  exit 1
fi

export LANG="${LANG:-en_US.UTF-8}"
export LC_ALL="${LC_ALL:-en_US.UTF-8}"

if [[ -d /opt/homebrew/bin ]]; then
  export PATH="/opt/homebrew/bin:${PATH}"
fi
if [[ -d /usr/local/bin ]]; then
  export PATH="/usr/local/bin:${PATH}"
fi

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$REPO_ROOT"

version="$(grep -E '^version:' pubspec.yaml | head -1 | sed 's/^version:[[:space:]]*//' | tr -d '\r' | sed 's/[[:space:]]*$//')"
if [[ -z "$version" ]]; then
  echo "Could not read version from pubspec.yaml." >&2
  exit 1
fi
version_tag="${version%%+*}"
marketing_version="${version_tag%%-*}"
if [[ ! "$marketing_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "iOS marketing version must be MAJOR.MINOR.PATCH (got ${marketing_version})." >&2
  exit 1
fi

# Login shells may add Flutter via ~/.bash_profile; non-login runner shells do not.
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
    "${HOME}/src/sdk/flutter/flutter/bin/flutter" \
    "${HOME}/develop/flutter/bin/flutter" \
    "${HOME}/Flutter/flutter/bin/flutter" \
    "${HOME}/.local/share/sdk/flutter/bin/flutter"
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

echo "Building Contact Quick Share iOS ${version} (CFBundleShortVersionString: ${marketing_version})"
echo "Flutter: ${flutter_bin}"

identity="$(security find-identity -v -p codesigning | sed -n 's/.*"\(Apple Distribution:[^"]*\)".*/\1/p' | head -1)"
if [[ -z "$identity" ]]; then
  echo "No Apple Distribution certificate found in the login keychain." >&2
  echo "Unlock the login keychain or install the certificate via Xcode → Settings → Accounts → Manage Certificates." >&2
  exit 1
fi
echo "Signing with: $identity"

# shellcheck source=ios-app-store-profile.sh
source "$(dirname "$0")/ios-app-store-profile.sh"
prepare_ios_app_store_profile

export_options_dir=""
cleanup_ios_release() {
  if [[ -n "${export_options_dir:-}" && -d "$export_options_dir" ]]; then
    rm -rf "$export_options_dir"
  fi
  cleanup_ios_app_store_profile
}
trap cleanup_ios_release EXIT

export_options_dir="$(mktemp -d)"
export_options_plist="${export_options_dir}/ExportOptions.plist"
write_ios_export_options_plist "$export_options_plist" "$IOS_PROVISIONPROFILE_UUID"

# Avoid stale simulator-marked native slices when archiving after simulator runs.
if [[ -d "${REPO_ROOT}/build/ios" ]]; then
  echo "Cleaning stale build/ios before archiving..."
  "$flutter_bin" clean
  "$flutter_bin" pub get
fi

"$flutter_bin" build ipa --release \
  --build-name="${marketing_version}" \
  --export-options-plist="$export_options_plist"

ipa_dir="${REPO_ROOT}/build/ios/ipa"
ipa_built=""
for candidate in "$ipa_dir"/*.ipa; do
  if [[ -f "$candidate" ]]; then
    ipa_built="$candidate"
    break
  fi
done
if [[ -z "$ipa_built" ]]; then
  echo "No .ipa found in $ipa_dir" >&2
  exit 1
fi

out_dir="${REPO_ROOT}/dist/ios/${version_tag}"
rm -rf "$out_dir"
mkdir -p "$out_dir"
out_ipa="${out_dir}/contact-quick-share-v${version_tag}.ipa"
cp -f "$ipa_built" "$out_ipa"
echo "iOS App Store IPA: $out_ipa"
