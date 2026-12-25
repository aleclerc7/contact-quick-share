#!/usr/bin/env python3
"""Upload localized screenshots (and optional What's New release notes) to
Apple App Store Connect via the official App Store Connect API v1.

Requires:
  - PyJWT
  - cryptography
  - requests
  - Pillow

Safety:
  - `--dry-run` validates every file, locale mapping, and release note locally with NO credentials.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sys
import time
from pathlib import Path
from typing import Any

from PIL import Image

SCRIPT_DIR = Path(__file__).resolve().parent
STORE_DIR = SCRIPT_DIR.parent
DESIGN_DIR = STORE_DIR.parent
APP_DIR = DESIGN_DIR.parent

APPLE_DIR = STORE_DIR / "apple-app-store"
LISTINGS_PATH = STORE_DIR / "store-listings.json"
RELEASE_NOTES_PATH = APP_DIR / "docs" / "release_notes.txt"

API_BASE = "https://api.appstoreconnect.apple.com"
DEFAULT_APP_ID = "6761440217"
DEFAULT_SUPPORT_URL = "https://aleclerc7.github.io/contact-quick-share/"

# Repo locale folder -> exact Apple App Store Connect API locale code (case-sensitive!)
LOCALE_MAP: dict[str, str] = {
    "en-US": "en-US",
    "fr-FR": "fr-FR",
    "es-ES": "es-ES",
    "pt-BR": "pt-BR",
    "de-DE": "de-DE",
    "it-IT": "it",
    "nl-NL": "nl-NL",
    "pl-PL": "pl",
}

DEFAULT_LOCALES = tuple(LOCALE_MAP.keys())
SLIDE_IDS = (
    "01-home",
    "02-qr-dark",
    "03-qr-branded",
    "04-selective-share",
    "05-customize",
    "06-settings",
)

# CLI target -> (App Store screenshotDisplayType, subfolder name, expected (w, h))
# Note: App Store Connect API uses APP_IPHONE_67 as the largest iPhone enum
# (1320x2868 and 1290x2796 are both accepted by App Store Connect for 6.9"/6.7").
TARGET_SPECS: dict[str, tuple[str, str, tuple[int, int]]] = {
    "iphone": ("APP_IPHONE_67", "iphone-6.9", (1320, 2868)),
    "ipad": ("APP_IPAD_PRO_3GEN_129", "ipad-13", (2752, 2064)),
}

EDITABLE_STATES = {
    "PREPARE_FOR_SUBMISSION",
    "DEVELOPER_REJECTED",
    "METADATA_REJECTED",
    "REJECTED",
    "INVALID_BINARY",
}

MAX_WHATS_NEW_CHARS = 4000
MAX_NAME_CHARS = 30
MAX_SUBTITLE_CHARS = 30
MAX_PROMO_CHARS = 170
MAX_KEYWORDS_CHARS = 100
MAX_DESC_CHARS = 4000


def load_apple_listings(path: Path, locales: list[str]) -> dict[str, dict[str, str]]:
    if not path.is_file():
        raise FileNotFoundError(f"Store listings file not found: {path}")
    data = json.loads(path.read_text(encoding="utf-8")).get("locales", {})
    out: dict[str, dict[str, str]] = {}
    for locale in locales:
        entry = data.get(locale, {}).get("apple")
        if not isinstance(entry, dict):
            raise ValueError(f"Missing apple listing copy for locale '{locale}' in {path}")
        name = str(entry.get("name", "")).strip()
        subtitle = str(entry.get("subtitle", "")).strip()
        promo = str(entry.get("promotionalText", "")).strip()
        keywords = str(entry.get("keywords", "")).strip()
        desc = str(entry.get("description", "")).strip()
        if not name or len(name) > MAX_NAME_CHARS:
            raise ValueError(f"Invalid Apple name for {locale} (len={len(name)}, max={MAX_NAME_CHARS})")
        if not subtitle or len(subtitle) > MAX_SUBTITLE_CHARS:
            raise ValueError(f"Invalid Apple subtitle for {locale} (len={len(subtitle)}, max={MAX_SUBTITLE_CHARS})")
        if len(promo) > MAX_PROMO_CHARS:
            raise ValueError(f"Invalid Apple promotionalText for {locale} (len={len(promo)}, max={MAX_PROMO_CHARS})")
        if len(keywords) > MAX_KEYWORDS_CHARS:
            raise ValueError(f"Invalid Apple keywords for {locale} (len={len(keywords)}, max={MAX_KEYWORDS_CHARS})")
        if not desc or len(desc) > MAX_DESC_CHARS:
            raise ValueError(f"Invalid Apple description for {locale} (len={len(desc)}, max={MAX_DESC_CHARS})")
        out[locale] = {
            "name": name,
            "subtitle": subtitle,
            "promotionalText": promo,
            "keywords": keywords,
            "description": desc,
        }
    return out


def parse_release_notes(path: Path) -> dict[str, str]:
    if not path.is_file():
        raise FileNotFoundError(f"Release notes file not found: {path}")
    text = path.read_text(encoding="utf-8")
    notes: dict[str, str] = {}
    for match in re.finditer(r"<([a-zA-Z]{2}-[a-zA-Z]{2})>\s*(.*?)\s*</\1>", text, re.S):
        notes[match.group(1)] = match.group(2).strip()
    return notes


def validate_png(path: Path, expected_size: tuple[int, int]) -> int:
    if not path.is_file():
        raise FileNotFoundError(f"Missing image: {path}")
    size_bytes = path.stat().st_size
    if size_bytes == 0:
        raise ValueError(f"Empty image: {path}")
    with Image.open(path) as im:
        if im.size != expected_size:
            raise ValueError(f"Size mismatch for {path}: got {im.size}, expected {expected_size}")
        if im.mode != "RGB":
            raise ValueError(f"App Store PNG must be RGB (no alpha): {path} (got {im.mode})")
    return size_bytes


def md5_hex(data: bytes) -> str:
    return hashlib.md5(data).hexdigest()


class AscClient:
    """Minimal App Store Connect API client with automatic ES256 JWT refresh."""

    def __init__(self, key_id: str, issuer_id: str, private_key_path: Path) -> None:
        import requests  # type: ignore[import-not-found]

        if not private_key_path.is_file():
            raise FileNotFoundError(
                f"App Store Connect .p8 private key not found: {private_key_path}\n"
                "See design/store/UPLOAD_API_SETUP.md."
            )
        self._key_id = key_id
        self._issuer_id = issuer_id
        self._private_key = private_key_path.read_text(encoding="utf-8")
        self._token = ""
        self._token_exp = 0
        self._session = requests.Session()

    def _auth_header(self) -> dict[str, str]:
        import jwt  # type: ignore[import-not-found]

        now = int(time.time())
        if not self._token or now >= self._token_exp - 60:
            exp = now + 900  # 15 min (max allowed by Apple is 20 min)
            payload = {
                "iss": self._issuer_id,
                "iat": now,
                "exp": exp,
                "aud": "appstoreconnect-v1",
            }
            self._token = jwt.encode(
                payload,
                self._private_key,
                algorithm="ES256",
                headers={"kid": self._key_id},
            )
            self._token_exp = exp
        return {"Authorization": f"Bearer {self._token}"}

    def request(
        self,
        method: str,
        path: str,
        *,
        params: dict[str, Any] | None = None,
        json_body: dict[str, Any] | None = None,
        attempts: int = 4,
    ) -> dict[str, Any]:
        url = path if path.startswith("http") else f"{API_BASE}{path}"
        for i in range(1, attempts + 1):
            headers = self._auth_header()
            if json_body is not None:
                headers["Content-Type"] = "application/json"
            resp = self._session.request(
                method,
                url,
                headers=headers,
                params=params,
                json=json_body,
                timeout=60,
            )
            if resp.status_code in (429, 500, 502, 503, 504) and i < attempts:
                wait = 2 ** i
                print(f"  [retry {i}/{attempts}] {method} {path} -> HTTP {resp.status_code}; sleeping {wait}s...")
                time.sleep(wait)
                continue
            if not resp.ok:
                raise RuntimeError(f"ASC API {method} {path} failed ({resp.status_code}): {resp.text}")
            if not resp.content:
                return {}
            return resp.json()
        raise RuntimeError(f"Exhausted retries for {method} {path}")

    def find_editable_version(self, app_id: str, wanted_version: str | None) -> tuple[str, str, str]:
        data = self.request(
            "GET",
            f"/v1/apps/{app_id}/appStoreVersions",
            params={"filter[platform]": "IOS", "limit": 20},
        ).get("data", [])
        if wanted_version:
            for v in data:
                attrs = v.get("attributes", {})
                if attrs.get("versionString") == wanted_version:
                    state = attrs.get("appStoreState", "")
                    if state not in EDITABLE_STATES:
                        raise RuntimeError(
                            f"iOS version {wanted_version} is in state '{state}' (not editable). "
                            "Create a new draft version in App Store Connect first."
                        )
                    return v["id"], wanted_version, state
            raise RuntimeError(f"iOS version '{wanted_version}' not found for app {app_id}.")

        for v in data:
            attrs = v.get("attributes", {})
            state = attrs.get("appStoreState", "")
            if state in EDITABLE_STATES:
                return v["id"], attrs.get("versionString", "?"), state
        states = [(v.get("attributes", {}).get("versionString"), v.get("attributes", {}).get("appStoreState")) for v in data]
        raise RuntimeError(
            f"No editable iOS appStoreVersion found for app {app_id}. Found: {states}.\n"
            "Create a new version (e.g. next release) in App Store Connect first."
        )

    def get_or_create_app_info_localization(self, app_info_id: str, asc_locale: str) -> str | None:
        items = self.request(
            "GET",
            f"/v1/appInfos/{app_info_id}/appInfoLocalizations",
            params={"limit": 50},
        ).get("data", [])
        by_locale = {
            item["attributes"]["locale"]: item["id"]
            for item in items
            if "locale" in item.get("attributes", {})
        }
        if asc_locale in by_locale:
            return by_locale[asc_locale]
        if asc_locale == "en-US" and "en-CA" in by_locale:
            return by_locale["en-CA"]
        try:
            created = self.request(
                "POST",
                "/v1/appInfoLocalizations",
                json_body={
                    "data": {
                        "type": "appInfoLocalizations",
                        "attributes": {"locale": asc_locale},
                        "relationships": {
                            "appInfo": {"data": {"type": "appInfos", "id": app_info_id}}
                        },
                    }
                },
            )
            print(f"  Created App Info localization: {asc_locale}")
            return created["data"]["id"]
        except RuntimeError as exc:
            if "DUPLICATE_NAME.DIFFERENT_ACCOUNT" in str(exc):
                print(
                    f"  WARNING: Skipping appInfo '{asc_locale}' (duplicate name in storefront).",
                    file=sys.stderr,
                )
                return None
            raise

    def get_editable_app_info_id(self, app_id: str) -> str:
        items = self.request(
            "GET",
            f"/v1/apps/{app_id}/appInfos",
            params={"limit": 10},
        ).get("data", [])
        for item in items:
            if item.get("attributes", {}).get("appStoreState") in EDITABLE_STATES:
                return item["id"]
        if items:
            return items[0]["id"]
        raise RuntimeError(f"No appInfo found for app {app_id}.")

    def list_localizations(self, version_id: str) -> dict[str, str]:
        items = self.request(
            "GET",
            f"/v1/appStoreVersions/{version_id}/appStoreVersionLocalizations",
            params={"limit": 50},
        ).get("data", [])
        return {
            item["attributes"]["locale"]: item["id"]
            for item in items
            if "locale" in item.get("attributes", {})
        }

    def get_or_create_localization(
        self,
        version_id: str,
        asc_locale: str,
        existing: dict[str, str] | None = None,
    ) -> str | None:
        if existing is None:
            existing = self.list_localizations(version_id)
        if asc_locale in existing:
            return existing[asc_locale]
        # Primary English apps created in Canada use 'en-CA' instead of 'en-US'.
        if asc_locale == "en-US" and "en-CA" in existing:
            print("  Using existing App Store locale 'en-CA' for en-US assets.")
            return existing["en-CA"]
        try:
            created = self.request(
                "POST",
                "/v1/appStoreVersionLocalizations",
                json_body={
                    "data": {
                        "type": "appStoreVersionLocalizations",
                        "attributes": {"locale": asc_locale},
                        "relationships": {
                            "appStoreVersion": {
                                "data": {"type": "appStoreVersions", "id": version_id}
                            }
                        },
                    }
                },
            )
            loc_id = created["data"]["id"]
            existing[asc_locale] = loc_id
            print(f"  Created App Store localization: {asc_locale}")
            return loc_id
        except RuntimeError as exc:
            if "DUPLICATE_NAME.DIFFERENT_ACCOUNT" in str(exc):
                print(
                    f"  WARNING: Skipping '{asc_locale}' (Apple rejected creating it because another "
                    "account owns 'Contact Quick Share' in that storefront). "
                    "Add it manually in App Store Connect with a slightly different name to upload it.",
                    file=sys.stderr,
                )
                return None
            raise

    def get_or_create_screenshot_set(self, loc_id: str, display_type: str) -> str:
        items = self.request(
            "GET",
            f"/v1/appStoreVersionLocalizations/{loc_id}/appScreenshotSets",
            params={"limit": 50},
        ).get("data", [])
        for item in items:
            if item.get("attributes", {}).get("screenshotDisplayType") == display_type:
                return item["id"]
        created = self.request(
            "POST",
            "/v1/appScreenshotSets",
            json_body={
                "data": {
                    "type": "appScreenshotSets",
                    "attributes": {"screenshotDisplayType": display_type},
                    "relationships": {
                        "appStoreVersionLocalization": {
                            "data": {"type": "appStoreVersionLocalizations", "id": loc_id}
                        }
                    },
                }
            },
        )
        return created["data"]["id"]

    def replace_screenshots(self, set_id: str, files: list[Path]) -> None:
        import requests  # type: ignore[import-not-found]

        existing = self.request(
            "GET",
            f"/v1/appScreenshotSets/{set_id}/appScreenshots",
            params={"limit": 50},
        ).get("data", [])
        for shot in existing:
            self.request("DELETE", f"/v1/appScreenshots/{shot['id']}")

        for path in files:
            raw_bytes = path.read_bytes()
            checksum = md5_hex(raw_bytes)
            reserved = self.request(
                "POST",
                "/v1/appScreenshots",
                json_body={
                    "data": {
                        "type": "appScreenshots",
                        "attributes": {
                            "fileSize": len(raw_bytes),
                            "fileName": path.name,
                        },
                        "relationships": {
                            "appScreenshotSet": {
                                "data": {"type": "appScreenshotSets", "id": set_id}
                            }
                        },
                    }
                },
            )["data"]
            shot_id = reserved["id"]
            for op in reserved["attributes"]["uploadOperations"]:
                offset = op["offset"]
                length = op["length"]
                headers = {h["name"]: h["value"] for h in op["requestHeaders"]}
                chunk = raw_bytes[offset : offset + length]
                resp = requests.request(
                    op["method"],
                    op["url"],
                    headers=headers,
                    data=chunk,
                    timeout=120,
                )
                if not resp.ok:
                    raise RuntimeError(
                        f"Chunk upload failed for {path.name} ({resp.status_code}): {resp.text}"
                    )
            self.request(
                "PATCH",
                f"/v1/appScreenshots/{shot_id}",
                json_body={
                    "data": {
                        "type": "appScreenshots",
                        "id": shot_id,
                        "attributes": {
                            "uploaded": True,
                            "sourceFileChecksum": checksum,
                        },
                    }
                },
            )


def build_upload_plan(
    locales: list[str],
    targets: list[str],
) -> list[tuple[str, str, str, list[Path]]]:
    """Returns list of (repo_locale, asc_locale, display_type, ordered_files)."""
    plan: list[tuple[str, str, str, list[Path]]] = []
    for locale in locales:
        asc_locale = LOCALE_MAP[locale]
        for target in targets:
            display_type, folder, expected_size = TARGET_SPECS[target]
            files = [APPLE_DIR / locale / folder / f"{slide_id}.png" for slide_id in SLIDE_IDS]
            for f in files:
                validate_png(f, expected_size)
            plan.append((locale, asc_locale, display_type, files))
    return plan


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Upload localized screenshots & optional What's New notes to App Store Connect."
    )
    parser.add_argument(
        "--app-id",
        default=os.environ.get("APP_STORE_APP_ID", DEFAULT_APP_ID),
        help=f"App Store Connect numeric app ID (default: {DEFAULT_APP_ID})",
    )
    parser.add_argument(
        "--key-id",
        default=os.environ.get("APP_STORE_KEY_ID"),
        help="App Store Connect API Key ID (or set APP_STORE_KEY_ID)",
    )
    parser.add_argument(
        "--issuer-id",
        default=os.environ.get("APP_STORE_ISSUER_ID"),
        help="App Store Connect Issuer ID (or set APP_STORE_ISSUER_ID)",
    )
    parser.add_argument(
        "--private-key",
        type=Path,
        default=Path(os.environ["APP_STORE_PRIVATE_KEY_PATH"])
        if os.environ.get("APP_STORE_PRIVATE_KEY_PATH")
        else None,
        help="Path to AuthKey_XXXX.p8 file (or set APP_STORE_PRIVATE_KEY_PATH)",
    )
    parser.add_argument(
        "--version",
        default=None,
        help="Target iOS version string (default: auto-pick editable version)",
    )
    parser.add_argument(
        "--langs",
        nargs="+",
        default=list(DEFAULT_LOCALES),
        help="Repo locales to upload (default: all 8 locales)",
    )
    parser.add_argument(
        "--targets",
        nargs="+",
        choices=list(TARGET_SPECS.keys()),
        default=list(TARGET_SPECS.keys()),
        help="Device screenshot sets to upload (default: iphone ipad)",
    )
    parser.add_argument(
        "--skip-screenshots",
        action="store_true",
        help="Do not upload screenshots (useful with --release-notes or --update-text)",
    )
    parser.add_argument(
        "--update-text",
        action="store_true",
        help="Update localized name, subtitle, promo text, keywords & description from store-listings.json",
    )
    parser.add_argument(
        "--listings-file",
        type=Path,
        default=LISTINGS_PATH,
        help="Path to store-listings.json",
    )
    parser.add_argument(
        "--release-notes",
        action="store_true",
        help="Update What's New text from docs/release_notes.txt",
    )
    parser.add_argument(
        "--release-notes-file",
        type=Path,
        default=RELEASE_NOTES_PATH,
        help="Path to release_notes.txt",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Validate all files and print upload plan without calling the API",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    unknown = [l for l in args.langs if l not in LOCALE_MAP]
    if unknown:
        print(f"ERROR: Unsupported locale(s): {', '.join(unknown)}", file=sys.stderr)
        return 2

    plan: list[tuple[str, str, str, list[Path]]] = []
    if not args.skip_screenshots:
        plan = build_upload_plan(args.langs, args.targets)

    listings_by_locale: dict[str, dict[str, str]] = {}
    if args.update_text:
        listings_by_locale = load_apple_listings(args.listings_file, args.langs)

    notes_by_locale: dict[str, str] = {}
    if args.release_notes:
        notes_by_locale = parse_release_notes(args.release_notes_file)
        for locale in args.langs:
            if locale not in notes_by_locale:
                print(f"ERROR: Missing <{locale}> block in {args.release_notes_file}", file=sys.stderr)
                return 2
            nlen = len(notes_by_locale[locale])
            if nlen > MAX_WHATS_NEW_CHARS:
                print(f"ERROR: What's New for {locale} exceeds {MAX_WHATS_NEW_CHARS} chars ({nlen})", file=sys.stderr)
                return 2

    total_files = sum(len(files) for _, _, _, files in plan)
    print(f"App Store Connect plan for app {args.app_id}:")
    print(f"  Locales ({len(args.langs)}): {', '.join(f'{l}->{LOCALE_MAP[l]}' for l in args.langs)}")
    if not args.skip_screenshots:
        print(f"  Screenshots to upload: {total_files} file(s) across {len(plan)} set(s)")
    if args.update_text:
        print(f"  Store listing text: {len(listings_by_locale)} locale(s) from {args.listings_file.name}")
    if args.release_notes:
        print(f"  What's New notes: {len(args.langs)} locale(s)")

    if args.dry_run:
        for locale, asc_locale, display_type, files in plan:
            print(f"  [dry-run] {locale} ({asc_locale}) / {display_type}: {len(files)} file(s)")
        for locale, body in listings_by_locale.items():
            print(
                f"  [dry-run] {locale} ({LOCALE_MAP[locale]}) / listing text: "
                f"name={len(body['name'])}, sub={len(body['subtitle'])}, "
                f"kw={len(body['keywords'])}, desc={len(body['description'])}"
            )
        for locale in args.langs if args.release_notes else []:
            print(f"  [dry-run] {locale} ({LOCALE_MAP[locale]}) / whatsNew: {len(notes_by_locale[locale])} chars")
        print("App Store Connect dry-run OK (no API calls made).")
        return 0

    if not args.key_id or not args.issuer_id or args.private_key is None:
        print(
            "ERROR: Missing App Store Connect credentials.\n"
            "Pass --key-id, --issuer-id, --private-key (or set APP_STORE_KEY_ID, "
            "APP_STORE_ISSUER_ID, APP_STORE_PRIVATE_KEY_PATH).\n"
            "See design/store/UPLOAD_API_SETUP.md.",
            file=sys.stderr,
        )
        return 2

    client = AscClient(args.key_id, args.issuer_id, args.private_key)
    version_id, version_str, state = client.find_editable_version(args.app_id, args.version)
    print(f"Target iOS version: {version_str} (id={version_id}, state={state})")

    existing_locs = client.list_localizations(version_id)
    loc_ids: dict[str, str] = {}
    for locale in args.langs:
        asc_locale = LOCALE_MAP[locale]
        loc_id = client.get_or_create_localization(version_id, asc_locale, existing_locs)
        if loc_id is not None:
            loc_ids[locale] = loc_id

    if args.update_text:
        app_info_id = client.get_editable_app_info_id(args.app_id)
        for locale, body in listings_by_locale.items():
            if locale not in loc_ids:
                continue
            asc_locale = LOCALE_MAP[locale]
            info_loc_id = client.get_or_create_app_info_localization(app_info_id, asc_locale)
            if info_loc_id is not None:
                client.request(
                    "PATCH",
                    f"/v1/appInfoLocalizations/{info_loc_id}",
                    json_body={
                        "data": {
                            "type": "appInfoLocalizations",
                            "id": info_loc_id,
                            "attributes": {
                                "name": body["name"],
                                "subtitle": body["subtitle"],
                            },
                        }
                    },
                )
            loc_id = loc_ids[locale]
            client.request(
                "PATCH",
                f"/v1/appStoreVersionLocalizations/{loc_id}",
                json_body={
                    "data": {
                        "type": "appStoreVersionLocalizations",
                        "id": loc_id,
                        "attributes": {
                            "promotionalText": body["promotionalText"],
                            "keywords": body["keywords"],
                            "description": body["description"],
                            "supportUrl": DEFAULT_SUPPORT_URL,
                            "marketingUrl": DEFAULT_SUPPORT_URL,
                        },
                    }
                },
            )
            print(f"  Updated listing text: {locale} ({asc_locale})")

    if args.release_notes:
        for locale in args.langs:
            if locale not in loc_ids:
                continue
            loc_id = loc_ids[locale]
            client.request(
                "PATCH",
                f"/v1/appStoreVersionLocalizations/{loc_id}",
                json_body={
                    "data": {
                        "type": "appStoreVersionLocalizations",
                        "id": loc_id,
                        "attributes": {"whatsNew": notes_by_locale[locale]},
                    }
                },
            )
            print(f"  Updated What's New: {locale} ({LOCALE_MAP[locale]})")

    for locale, asc_locale, display_type, files in plan:
        if locale not in loc_ids:
            continue
        loc_id = loc_ids[locale]
        set_id = client.get_or_create_screenshot_set(loc_id, display_type)
        print(f"  Replacing {locale} ({asc_locale}) / {display_type} ({len(files)} file(s))...")
        client.replace_screenshots(set_id, files)

    print("App Store Connect upload OK.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
