#!/usr/bin/env python3
"""Upload localized graphics (and optional release notes) to Google Play Console
via the official Google Play Developer Publishing API v3 (androidpublisher).

Requires:
  - google-api-python-client
  - google-auth
  - Pillow

Safety:
  - `--dry-run` validates every file, locale, and release note locally with NO credentials.
  - `--validate-only` uploads to a temporary Play edit and calls `edits.validate` without committing.
"""

from __future__ import annotations

import argparse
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

PLAY_DIR = STORE_DIR / "google-play"
LISTINGS_PATH = STORE_DIR / "store-listings.json"
RELEASE_NOTES_PATH = APP_DIR / "docs" / "release_notes.txt"

DEFAULT_PACKAGE = "io.github.aleclerc7.contact_quick_share"
DEFAULT_LOCALES = (
    "en-US",
    "fr-FR",
    "es-ES",
    "pt-BR",
    "de-DE",
    "it-IT",
    "nl-NL",
    "pl-PL",
)
SLIDE_IDS = (
    "01-home",
    "02-qr-dark",
    "03-qr-branded",
    "04-selective-share",
    "05-customize",
    "06-settings",
)

# Maps CLI target key -> (Play API imageType, subfolder relative to locale dir, expected (w, h))
TARGET_SPECS: dict[str, tuple[str, str, tuple[int, int]]] = {
    "featureGraphic": ("featureGraphic", "feature-graphic-1024x500.png", (1024, 500)),
    "phone": ("phoneScreenshots", "phone", (1080, 1920)),
    "tablet7": ("sevenInchScreenshots", "tablet-7in", (1920, 1080)),
    "tablet10": ("tenInchScreenshots", "tablet-10in", (2560, 1440)),
}

ICON_PATH = PLAY_DIR / "icon-512x512.png"
ICON_SIZE = (512, 512)
MAX_RELEASE_NOTES_CHARS = 500
MAX_TITLE_CHARS = 30
MAX_SHORT_DESC_CHARS = 80
MAX_FULL_DESC_CHARS = 4000
SCOPES = ["https://www.googleapis.com/auth/androidpublisher"]


def load_play_listings(path: Path, locales: list[str]) -> dict[str, dict[str, str]]:
    if not path.is_file():
        raise FileNotFoundError(f"Store listings file not found: {path}")
    data = json.loads(path.read_text(encoding="utf-8")).get("locales", {})
    out: dict[str, dict[str, str]] = {}
    for locale in locales:
        entry = data.get(locale, {}).get("play")
        if not isinstance(entry, dict):
            raise ValueError(f"Missing play listing copy for locale '{locale}' in {path}")
        title = str(entry.get("title", "")).strip()
        short_desc = str(entry.get("shortDescription", "")).strip()
        full_desc = str(entry.get("fullDescription", "")).strip()
        if not title or len(title) > MAX_TITLE_CHARS:
            raise ValueError(f"Invalid Play title for {locale} (len={len(title)}, max={MAX_TITLE_CHARS})")
        if not short_desc or len(short_desc) > MAX_SHORT_DESC_CHARS:
            raise ValueError(f"Invalid Play shortDescription for {locale} (len={len(short_desc)}, max={MAX_SHORT_DESC_CHARS})")
        if not full_desc or len(full_desc) > MAX_FULL_DESC_CHARS:
            raise ValueError(f"Invalid Play fullDescription for {locale} (len={len(full_desc)}, max={MAX_FULL_DESC_CHARS})")
        out[locale] = {
            "language": locale,
            "title": title,
            "shortDescription": short_desc,
            "fullDescription": full_desc,
        }
    return out


def parse_release_notes(path: Path) -> dict[str, str]:
    """Parses `<en-US>...</en-US>` blocks from docs/release_notes.txt."""
    if not path.is_file():
        raise FileNotFoundError(f"Release notes file not found: {path}")
    text = path.read_text(encoding="utf-8")
    notes: dict[str, str] = {}
    for match in re.finditer(r"<([a-zA-Z]{2}-[a-zA-Z]{2})>\s*(.*?)\s*</\1>", text, re.S):
        locale = match.group(1)
        body = match.group(2).strip()
        notes[locale] = body
    return notes


def validate_png(path: Path, expected_size: tuple[int, int], max_bytes: int) -> None:
    if not path.is_file():
        raise FileNotFoundError(f"Missing image: {path}")
    size_bytes = path.stat().st_size
    if size_bytes == 0:
        raise ValueError(f"Empty image: {path}")
    if size_bytes > max_bytes:
        raise ValueError(f"Image too large ({size_bytes} > {max_bytes} bytes): {path}")
    with Image.open(path) as im:
        if im.size != expected_size:
            raise ValueError(f"Size mismatch for {path}: got {im.size}, expected {expected_size}")
        if im.mode != "RGB":
            raise ValueError(f"Image must be RGB (no alpha channel): {path} (got {im.mode})")


def build_upload_plan(
    locales: list[str],
    targets: list[str],
    *,
    include_icon: bool,
) -> list[tuple[str, str, list[Path]]]:
    """Returns list of (locale, api_image_type, ordered_files) and validates every file."""
    plan: list[tuple[str, str, list[Path]]] = []

    if include_icon:
        validate_png(ICON_PATH, ICON_SIZE, 1024 * 1024)
        for locale in locales:
            plan.append((locale, "icon", [ICON_PATH]))

    for locale in locales:
        loc_dir = PLAY_DIR / locale
        for target in targets:
            api_type, rel, expected_size = TARGET_SPECS[target]
            if target == "featureGraphic":
                p = loc_dir / rel
                validate_png(p, expected_size, 15 * 1024 * 1024)
                plan.append((locale, api_type, [p]))
            else:
                files = [loc_dir / rel / f"{slide_id}.png" for slide_id in SLIDE_IDS]
                for f in files:
                    validate_png(f, expected_size, 8 * 1024 * 1024)
                plan.append((locale, api_type, files))
    return plan


def retry_call(fn, *, label: str, attempts: int = 4) -> Any:
    last_exc: Exception | None = None
    for i in range(1, attempts + 1):
        try:
            return fn()
        except Exception as exc:  # noqa: BLE001
            last_exc = exc
            msg = str(exc)
            transient = any(code in msg for code in ("429", "500", "502", "503", "504", "timed out", "Connection"))
            if not transient or i == attempts:
                raise
            wait = 2 ** i
            print(f"  [retry {i}/{attempts}] {label} failed transiently ({exc}); sleeping {wait}s...")
            time.sleep(wait)
    assert last_exc is not None
    raise last_exc


def make_play_service(service_account_json: Path):
    if not service_account_json.is_file():
        raise FileNotFoundError(
            f"Google Play service account JSON not found: {service_account_json}\n"
            "See design/store/UPLOAD_API_SETUP.md to create and configure it."
        )
    from google.oauth2 import service_account  # type: ignore[import-not-found]
    from googleapiclient.discovery import build  # type: ignore[import-not-found]

    creds = service_account.Credentials.from_service_account_file(
        str(service_account_json),
        scopes=SCOPES,
    )
    return build("androidpublisher", "v3", credentials=creds, cache_discovery=False)


def apply_release_notes(
    service: Any,
    package: str,
    edit_id: str,
    track: str,
    version_code: int | None,
    notes_by_locale: dict[str, str],
    locales: list[str],
) -> None:
    track_data = retry_call(
        lambda: service.edits().tracks().get(packageName=package, editId=edit_id, track=track).execute(),
        label=f"tracks.get({track})",
    )
    releases = track_data.get("releases", [])
    if not releases:
        raise RuntimeError(f"No existing releases found on track '{track}'. Upload an AAB first or pick another track.")

    target_release = None
    if version_code is not None:
        for rel in releases:
            codes = [str(c) for c in rel.get("versionCodes", [])]
            if str(version_code) in codes:
                target_release = rel
                break
        if target_release is None:
            raise RuntimeError(
                f"Version code {version_code} not found on track '{track}'. "
                f"Available releases: {[r.get('versionCodes') for r in releases]}"
            )
    else:
        target_release = releases[0]

    existing_notes = {
        n["language"]: n["text"]
        for n in target_release.get("releaseNotes", [])
        if "language" in n and "text" in n
    }
    for locale in locales:
        if locale in notes_by_locale:
            existing_notes[locale] = notes_by_locale[locale]

    target_release["releaseNotes"] = [
        {"language": lang, "text": txt}
        for lang, txt in sorted(existing_notes.items())
    ]

    retry_call(
        lambda: service.edits().tracks().update(
            packageName=package,
            editId=edit_id,
            track=track,
            body={"track": track, "releases": releases},
        ).execute(),
        label=f"tracks.update({track})",
    )
    print(f"Updated release notes on track '{track}' (versionCodes={target_release.get('versionCodes')})")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Upload localized graphics & optional release notes to Google Play Console."
    )
    parser.add_argument(
        "--package",
        default=os.environ.get("GOOGLE_PLAY_PACKAGE", DEFAULT_PACKAGE),
        help=f"Android package name (default: {DEFAULT_PACKAGE})",
    )
    parser.add_argument(
        "--service-account",
        type=Path,
        default=Path(os.environ["GOOGLE_PLAY_SERVICE_ACCOUNT_JSON"])
        if os.environ.get("GOOGLE_PLAY_SERVICE_ACCOUNT_JSON")
        else None,
        help="Path to Google Cloud service account JSON key (or set GOOGLE_PLAY_SERVICE_ACCOUNT_JSON)",
    )
    parser.add_argument(
        "--langs",
        nargs="+",
        default=list(DEFAULT_LOCALES),
        help="Locales to upload (default: all 8 locales)",
    )
    parser.add_argument(
        "--targets",
        nargs="+",
        choices=list(TARGET_SPECS.keys()),
        default=list(TARGET_SPECS.keys()),
        help="Image slots to upload (default: featureGraphic phone tablet7 tablet10)",
    )
    parser.add_argument(
        "--include-icon",
        action="store_true",
        help="Also upload 512x512 icon to each selected locale",
    )
    parser.add_argument(
        "--skip-images",
        action="store_true",
        help="Do not upload images (useful with --release-notes or --update-text)",
    )
    parser.add_argument(
        "--update-text",
        action="store_true",
        help="Create/update localized Play store title, short & full descriptions from store-listings.json",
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
        help="Parse docs/release_notes.txt and update release notes on --track",
    )
    parser.add_argument(
        "--release-notes-file",
        type=Path,
        default=RELEASE_NOTES_PATH,
        help="Path to release_notes.txt",
    )
    parser.add_argument(
        "--track",
        default="internal",
        help="Play track for --release-notes (e.g. internal, alpha, beta, production)",
    )
    parser.add_argument(
        "--version-code",
        type=int,
        default=None,
        help="Specific versionCode to update when using --release-notes (default: latest on track)",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Validate all files and print upload plan without calling the API",
    )
    parser.add_argument(
        "--validate-only",
        action="store_true",
        help="Upload to a temporary Play edit and validate on Google servers without committing",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    unknown = [l for l in args.langs if l not in DEFAULT_LOCALES]
    if unknown:
        print(f"ERROR: Unsupported locale(s): {', '.join(unknown)}", file=sys.stderr)
        return 2

    plan: list[tuple[str, str, list[Path]]] = []
    if not args.skip_images:
        plan = build_upload_plan(args.langs, args.targets, include_icon=args.include_icon)

    listings_by_locale: dict[str, dict[str, str]] = {}
    if args.update_text:
        listings_by_locale = load_play_listings(args.listings_file, args.langs)

    notes_by_locale: dict[str, str] = {}
    if args.release_notes:
        notes_by_locale = parse_release_notes(args.release_notes_file)
        for locale in args.langs:
            if locale not in notes_by_locale:
                print(f"ERROR: Missing <{locale}> block in {args.release_notes_file}", file=sys.stderr)
                return 2
            nlen = len(notes_by_locale[locale])
            if nlen > MAX_RELEASE_NOTES_CHARS:
                print(
                    f"ERROR: Release notes for {locale} exceed {MAX_RELEASE_NOTES_CHARS} chars ({nlen})",
                    file=sys.stderr,
                )
                return 2

    total_files = sum(len(files) for _, _, files in plan)
    print(f"Google Play plan for {args.package}:")
    print(f"  Locales ({len(args.langs)}): {', '.join(args.langs)}")
    if not args.skip_images:
        print(f"  Images to upload: {total_files} file(s) across {len(plan)} slot(s)")
    if args.update_text:
        print(f"  Store listing text: {len(listings_by_locale)} locale(s) from {args.listings_file.name}")
    if args.release_notes:
        print(
            f"  Release notes: {len(args.langs)} locale(s) -> track '{args.track}' "
            f"(versionCode={args.version_code or 'latest'})"
        )

    if args.dry_run:
        for locale, api_type, files in plan:
            print(f"  [dry-run] {locale} / {api_type}: {len(files)} file(s)")
        for locale, body in listings_by_locale.items():
            print(
                f"  [dry-run] {locale} / listing text: "
                f"title={len(body['title'])}, short={len(body['shortDescription'])}, full={len(body['fullDescription'])}"
            )
        for locale in args.langs if args.release_notes else []:
            print(f"  [dry-run] {locale} / releaseNotes: {len(notes_by_locale[locale])} chars")
        print("Google Play dry-run OK (no API calls made).")
        return 0

    if args.service_account is None:
        print(
            "ERROR: Missing Google Play credentials. Pass --service-account /path/to/key.json "
            "or set GOOGLE_PLAY_SERVICE_ACCOUNT_JSON.\n"
            "See design/store/UPLOAD_API_SETUP.md.",
            file=sys.stderr,
        )
        return 2

    from googleapiclient.http import MediaFileUpload  # type: ignore[import-not-found]

    service = make_play_service(args.service_account)
    edit = service.edits().insert(body={}, packageName=args.package).execute()
    edit_id = edit["id"]
    print(f"Opened Play edit: {edit_id}")

    try:
        # Ensure listing objects exist before attaching images (keeps existing text untouched)
        existing_listings = {
            item["language"]
            for item in service.edits()
            .listings()
            .list(packageName=args.package, editId=edit_id)
            .execute()
            .get("listings", [])
        }
        # Update/create localized listing text FIRST so images can attach to newly added locales.
        if args.update_text:
            for locale, body in listings_by_locale.items():
                print(f"  Updating listing text: {locale}...")
                retry_call(
                    lambda loc=locale, b=body: service.edits().listings().update(
                        packageName=args.package,
                        editId=edit_id,
                        language=loc,
                        body=b,
                    ).execute(),
                    label=f"listings.update({locale})",
                )
                existing_listings.add(locale)

        missing_listings = [loc for loc in args.langs if loc not in existing_listings]
        if missing_listings and not args.skip_images:
            print(
                f"WARNING: These locales have no Play store listing text yet: {', '.join(missing_listings)}.\n"
                "Re-run with --update-text to create them automatically from store-listings.json, "
                "or create them once in Play Console.",
                file=sys.stderr,
            )

        for locale, api_type, files in plan:
            if locale not in existing_listings:
                print(f"  [skip] {locale} / {api_type} (no existing Play listing for this locale)")
                continue
            print(f"  Replacing {locale} / {api_type} ({len(files)} file(s))...")
            retry_call(
                lambda loc=locale, t=api_type: service.edits().images().deleteall(
                    packageName=args.package,
                    editId=edit_id,
                    language=loc,
                    imageType=t,
                ).execute(),
                label=f"images.deleteall({locale}, {api_type})",
            )
            for file_path in files:
                media = MediaFileUpload(str(file_path), mimetype="image/png", resumable=True)
                retry_call(
                    lambda loc=locale, t=api_type, m=media: service.edits().images().upload(
                        packageName=args.package,
                        editId=edit_id,
                        language=loc,
                        imageType=t,
                        media_body=m,
                    ).execute(),
                    label=f"images.upload({locale}, {api_type}, {file_path.name})",
                )

        if args.release_notes:
            apply_release_notes(
                service,
                args.package,
                edit_id,
                args.track,
                args.version_code,
                notes_by_locale,
                args.langs,
            )

        if args.validate_only:
            service.edits().validate(packageName=args.package, editId=edit_id).execute()
            service.edits().delete(packageName=args.package, editId=edit_id).execute()
            print("Google Play validation OK (edit discarded, nothing committed).")
            return 0

        committed = service.edits().commit(packageName=args.package, editId=edit_id).execute()
        print(f"Google Play commit OK (editId={committed.get('id')}).")
        return 0
    except Exception:
        try:
            service.edits().delete(packageName=args.package, editId=edit_id).execute()
        except Exception:  # noqa: BLE001
            pass
        raise


if __name__ == "__main__":
    raise SystemExit(main())
