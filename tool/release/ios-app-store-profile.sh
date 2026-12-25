#!/usr/bin/env bash
# Resolves and validates the App Store provisioning profile required to export
# the iOS IPA. Source this file, then call prepare_ios_app_store_profile.
#
# The profile is not committed. CI reads APPLE_IOS_PROVISIONPROFILE_BASE64.
# A manual run can use that variable, APPLE_IOS_PROVISIONPROFILE_PATH, or
# ~/.config/contact-quick-share/ios-app-store.mobileprovision.
# See docs/gitea-release.md.

IOS_TEAM_ID="T2257J2PN6"
IOS_BUNDLE_ID="io.github.aleclerc7.contactquickshare"

prepare_ios_app_store_profile() {
  IOS_PROVISIONPROFILE_PATH=""
  IOS_PROVISIONPROFILE_OWNED=0
  IOS_PROVISIONPROFILE_UUID=""
  IOS_PROVISIONPROFILE_NAME=""
  IOS_INSTALLED_PROFILES=()
  local local_file="${HOME}/.config/contact-quick-share/ios-app-store.mobileprovision"
  local encoded="${APPLE_IOS_PROVISIONPROFILE_BASE64:-}"
  local explicit="${APPLE_IOS_PROVISIONPROFILE_PATH:-}"

  if [[ -n "$encoded" ]]; then
    IOS_PROVISIONPROFILE_PATH="$(mktemp)"
    chmod 600 "$IOS_PROVISIONPROFILE_PATH"
    printf '%s' "$encoded" | tr -d '[:space:]' | base64 -d >"$IOS_PROVISIONPROFILE_PATH"
    IOS_PROVISIONPROFILE_OWNED=1
  elif [[ -n "$explicit" ]]; then
    IOS_PROVISIONPROFILE_PATH="$explicit"
  elif [[ -f "$local_file" ]]; then
    IOS_PROVISIONPROFILE_PATH="$local_file"
  fi

  if [[ -z "$IOS_PROVISIONPROFILE_PATH" || ! -f "$IOS_PROVISIONPROFILE_PATH" ]]; then
    echo "Missing App Store provisioning profile for iOS." >&2
    echo "Set APPLE_IOS_PROVISIONPROFILE_BASE64, APPLE_IOS_PROVISIONPROFILE_PATH," >&2
    echo "or place the profile at $local_file." >&2
    echo "Create an iOS App Store Connect distribution profile for ${IOS_BUNDLE_ID}." >&2
    exit 1
  fi

  local meta
  meta="$(python3 - "$IOS_PROVISIONPROFILE_PATH" "$IOS_TEAM_ID" "$IOS_BUNDLE_ID" <<'PY'
import datetime, plistlib, subprocess, sys

path, expected_team, expected_bundle_id = sys.argv[1:4]
expected_app_id = f"{expected_team}.{expected_bundle_id}"
raw = subprocess.check_output(["security", "cms", "-D", "-i", path])
profile = plistlib.loads(raw)
ents = profile.get("Entitlements") or {}
name = profile.get("Name") or ""
uuid = profile.get("UUID") or ""
team = (profile.get("TeamIdentifier") or [None])[0]
app_id = ents.get("application-identifier") or ""
platforms = profile.get("Platform") or []
expiration = profile.get("ExpirationDate")

errors = []
if "iOS" not in platforms:
    errors.append(f"profile platform is {platforms!r}, expected iOS")
if profile.get("ProvisionedDevices"):
    errors.append("profile lists ProvisionedDevices (Development or Ad Hoc); expected an App Store distribution profile")
if ents.get("get-task-allow"):
    errors.append("profile has get-task-allow=true (Development); expected an App Store distribution profile")
if team != expected_team:
    errors.append(f"profile team {team!r} does not match {expected_team}")
if app_id != expected_app_id:
    errors.append(f"profile App ID {app_id!r} does not match {expected_app_id}")
if not uuid:
    errors.append("profile has no UUID")
if isinstance(expiration, datetime.datetime):
    now = datetime.datetime.now(datetime.timezone.utc)
    exp = expiration if expiration.tzinfo else expiration.replace(tzinfo=datetime.timezone.utc)
    if exp <= now:
        errors.append(f"profile expired on {exp.isoformat()}")
if errors:
    print(f"Unusable iOS provisioning profile {name!r}:", file=sys.stderr)
    for error in errors:
        print(f"  {error}", file=sys.stderr)
    sys.exit(1)
print(uuid)
print(name)
PY
)"
  IOS_PROVISIONPROFILE_UUID="$(printf '%s\n' "$meta" | sed -n '1p')"
  IOS_PROVISIONPROFILE_NAME="$(printf '%s\n' "$meta" | sed -n '2p')"
  echo "Using iOS App Store profile: ${IOS_PROVISIONPROFILE_NAME} (${IOS_PROVISIONPROFILE_UUID})"

  # Xcode 16+ reads ~/Library/Developer/Xcode/UserData/Provisioning Profiles;
  # older Xcode reads ~/Library/MobileDevice/Provisioning Profiles.
  local dir dest
  for dir in \
    "${HOME}/Library/Developer/Xcode/UserData/Provisioning Profiles" \
    "${HOME}/Library/MobileDevice/Provisioning Profiles"
  do
    mkdir -p "$dir"
    dest="${dir}/${IOS_PROVISIONPROFILE_UUID}.mobileprovision"
    if [[ ! -f "$dest" ]]; then
      cp "$IOS_PROVISIONPROFILE_PATH" "$dest"
      IOS_INSTALLED_PROFILES+=("$dest")
    fi
  done
}

write_ios_export_options_plist() {
  local dest_plist="$1"
  local profile_uuid="$2"
  python3 - "$dest_plist" "$profile_uuid" "$IOS_TEAM_ID" "$IOS_BUNDLE_ID" <<'PY'
import plistlib, sys

dest_plist, profile_uuid, team_id, bundle_id = sys.argv[1:5]
options = {
    "method": "app-store-connect",
    "signingStyle": "manual",
    "teamID": team_id,
    "signingCertificate": "Apple Distribution",
    "provisioningProfiles": {
        bundle_id: profile_uuid,
    },
}
with open(dest_plist, "wb") as handle:
    plistlib.dump(options, handle)
PY
}

cleanup_ios_app_store_profile() {
  local dest
  for dest in "${IOS_INSTALLED_PROFILES[@]:-}"; do
    if [[ -n "$dest" && -f "$dest" ]]; then
      rm -f "$dest"
    fi
  done
  if [[ "${IOS_PROVISIONPROFILE_OWNED:-0}" == 1 && -n "${IOS_PROVISIONPROFILE_PATH:-}" ]]; then
    rm -f "$IOS_PROVISIONPROFILE_PATH"
  fi
}
