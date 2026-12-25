#!/usr/bin/env bash
# Alias for update-store-assets.sh (kept for backwards compatibility).
exec "$(cd "$(dirname "$0")" && pwd)/update-store-assets.sh" "$@"
