#!/usr/bin/env bash
# Tool 3 — Fetch signed mobile builds from a Gitea Actions 'Mobile release' run
# (or take local .aab/.ipa files) and upload them to Google Play Internal testing
# and/or Apple TestFlight.
#
# Usage:
#   bash tool/release/upload-test-build.sh --dry-run --run-id 123
#   bash tool/release/upload-test-build.sh --run-id 123 --store play --validate-only
#   bash tool/release/upload-test-build.sh --run-id 123 --store play
#   bash tool/release/upload-test-build.sh --run-id 123 --store all
#   bash tool/release/upload-test-build.sh --aab dist/android/1.2.0/contact-quick-share-v1.2.0.aab --store play

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
ENV_FILE="$APP_DIR/design/store/tools/stores.env"

if [[ -f "$ENV_FILE" ]]; then
  set -a
  # shellcheck disable=SC1090
  source "$ENV_FILE"
  set +a
fi

exec python3 "$SCRIPT_DIR/upload_test_build.py" "$@"
