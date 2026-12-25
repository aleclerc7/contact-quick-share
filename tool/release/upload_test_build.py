#!/usr/bin/env python3
# SPDX-FileCopyrightText: © 2026 Alexandre Leclerc
# SPDX-License-Identifier: MPL-2.0
"""Tool 3 — Download signed mobile builds from a Gitea Actions 'Mobile release'
run (or take local .aab/.ipa files) and upload them to test tracks:
  - Google Play: Internal testing track (with localized release_notes.txt)
  - Apple: TestFlight via xcrun altool (auto-runs on macOS; prints command on Linux)

Never uploads directly to production.
"""

from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
import urllib.error
import urllib.request
import zipfile
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
APP_DIR = SCRIPT_DIR.parent.parent
STORE_TOOLS_DIR = APP_DIR / "design" / "store" / "tools"
RELEASE_NOTES_PATH = APP_DIR / "docs" / "release_notes.txt"

DEFAULT_GITEA_SERVER = "https://gitea.leclerc.cc"
DEFAULT_GITEA_REPO = "aleclerc/contact-quick-share"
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
SCOPES = ["https://www.googleapis.com/auth/androidpublisher"]


def parse_release_notes(path: Path) -> dict[str, str]:
    if not path.is_file():
        raise FileNotFoundError(f"Release notes file not found: {path}")
    text = path.read_text(encoding="utf-8")
    notes: dict[str, str] = {}
    for match in re.finditer(r"<([a-zA-Z]{2}-[a-zA-Z]{2})>\s*(.*?)\s*</\1>", text, re.S):
        notes[match.group(1)] = match.group(2).strip()
    return notes


def gitea_get(api_url: str, token: str, *, accept: str = "application/json") -> bytes:
    req = urllib.request.Request(
        api_url,
        headers={
            "Authorization": f"token {token}",
            "Accept": accept,
            "User-Agent": "contact-quick-share-upload-test-build/1.0",
        },
        method="GET",
    )
    try:
        with urllib.request.urlopen(req, timeout=600) as resp:
            return resp.read()
    except urllib.error.HTTPError as err:
        body = err.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"Gitea API GET {api_url} failed (HTTP {err.code}): {body}") from err


def download_gitea_artifacts(
    *,
    server: str,
    repo: str,
    token: str,
    run_id: str,
    out_dir: Path,
    wanted: set[str],
) -> tuple[Path | None, Path | None, Path | None]:
    import json

    api = f"{server.rstrip('/')}/api/v1/repos/{repo.strip('/')}"
    raw = gitea_get(f"{api}/actions/runs/{run_id}/artifacts", token)
    payload = json.loads(raw.decode("utf-8"))
    artifacts = payload.get("artifacts", [])
    if not isinstance(artifacts, list) or not artifacts:
        raise RuntimeError(f"No artifacts found on Gitea Actions run {run_id}.")

    out_dir.mkdir(parents=True, exist_ok=True)
    by_name = {a.get("name"): a for a in artifacts if isinstance(a, dict)}

    for name in wanted:
        art = by_name.get(name)
        if not art:
            raise RuntimeError(
                f"Artifact '{name}' not found on run {run_id}. Available: {sorted(by_name.keys())}"
            )
        if art.get("expired") is True:
            raise RuntimeError(f"Artifact '{name}' on run {run_id} has expired.")
        art_id = art.get("id")
        print(f"Downloading Gitea artifact '{name}' (id={art_id})...")
        data = gitea_get(f"{api}/actions/artifacts/{art_id}/zip", token, accept="application/zip")
        zip_path = out_dir / f"{name}.zip"
        zip_path.write_bytes(data)
        unpack = out_dir / name
        if unpack.exists():
            shutil.rmtree(unpack)
        unpack.mkdir(parents=True)
        with zipfile.ZipFile(zip_path) as zf:
            zf.extractall(unpack)
        zip_path.unlink(missing_ok=True)

    aab = next((p for p in (out_dir / "android").rglob("*.aab")), None) if "android" in wanted else None
    apk = next((p for p in (out_dir / "android").rglob("*.apk")), None) if "android" in wanted else None
    ipa = next((p for p in (out_dir / "ios").rglob("*.ipa")), None) if "ios" in wanted else None
    return aab, apk, ipa


def upload_play_aab(
    *,
    package: str,
    service_account_json: Path,
    aab_path: Path,
    track: str,
    status: str,
    notes_by_locale: dict[str, str],
    locales: list[str],
    validate_only: bool,
) -> None:
    if not service_account_json.is_file():
        raise FileNotFoundError(
            f"Google Play service account JSON not found: {service_account_json}\n"
            "See design/store/UPLOAD_API_SETUP.md."
        )
    if not aab_path.is_file():
        raise FileNotFoundError(f"AAB not found: {aab_path}")

    from google.oauth2 import service_account  # type: ignore[import-not-found]
    from googleapiclient.discovery import build  # type: ignore[import-not-found]
    from googleapiclient.http import MediaFileUpload  # type: ignore[import-not-found]

    creds = service_account.Credentials.from_service_account_file(
        str(service_account_json),
        scopes=SCOPES,
    )
    service = build("androidpublisher", "v3", credentials=creds, cache_discovery=False)
    edit = service.edits().insert(body={}, packageName=package).execute()
    edit_id = edit["id"]
    print(f"Opened Play edit: {edit_id}")

    try:
        print(f"Uploading AAB ({aab_path.stat().st_size // (1024 * 1024)} MB): {aab_path.name}...")
        media = MediaFileUpload(
            str(aab_path),
            mimetype="application/octet-stream",
            resumable=True,
        )
        bundle = (
            service.edits()
            .bundles()
            .upload(packageName=package, editId=edit_id, media_body=media)
            .execute()
        )
        version_code = bundle["versionCode"]
        print(f"Uploaded bundle versionCode={version_code}")

        release_notes = [
            {"language": loc, "text": notes_by_locale[loc]}
            for loc in locales
            if loc in notes_by_locale
        ]
        release_obj: dict[str, Any] = {
            "versionCodes": [str(version_code)],
            "status": status,
        }
        if release_notes:
            release_obj["releaseNotes"] = release_notes

        service.edits().tracks().update(
            packageName=package,
            editId=edit_id,
            track=track,
            body={"track": track, "releases": [release_obj]},
        ).execute()
        print(
            f"Assigned versionCode={version_code} to track '{track}' "
            f"(status={status}, notes={len(release_notes)} locale(s))"
        )

        if validate_only:
            service.edits().validate(packageName=package, editId=edit_id).execute()
            service.edits().delete(packageName=package, editId=edit_id).execute()
            print("Google Play validation OK (edit discarded, nothing committed).")
            return

        committed = service.edits().commit(packageName=package, editId=edit_id).execute()
        print(f"Google Play commit OK (editId={committed.get('id')}).")
    except Exception:
        try:
            service.edits().delete(packageName=package, editId=edit_id).execute()
        except Exception:  # noqa: BLE001
            pass
        raise


def upload_ios_ipa(
    *,
    ipa_path: Path,
    key_id: str | None,
    issuer_id: str | None,
    dry_run: bool,
) -> None:
    if not ipa_path.is_file():
        raise FileNotFoundError(f"IPA not found: {ipa_path}")

    cmd = [
        "xcrun",
        "altool",
        "--upload-app",
        "--type",
        "ios",
        "-f",
        str(ipa_path),
    ]
    if key_id and issuer_id:
        cmd.extend(["--apiKey", key_id, "--apiIssuer", issuer_id])

    if sys.platform != "darwin" or shutil.which("xcrun") is None:
        print(
            "\nApple TestFlight IPA upload requires macOS (xcrun altool or Transporter).\n"
            f"IPA is ready at: {ipa_path}\n"
            "Run on your Mac:\n  " + " ".join(cmd)
        )
        return

    if dry_run:
        print("  [dry-run] Would run:", " ".join(cmd))
        return

    print("Uploading IPA to TestFlight via xcrun altool...")
    subprocess.run(cmd, check=True)
    print("TestFlight upload OK.")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Fetch Gitea Actions Mobile release builds and upload to Play Internal / TestFlight."
    )
    parser.add_argument(
        "--store",
        choices=("play", "apple", "all"),
        default="all",
        help="Target store(s) (default: all)",
    )
    parser.add_argument(
        "--run-id",
        default=None,
        help="Gitea Actions 'Mobile release' run ID to download artifacts from",
    )
    parser.add_argument("--aab", type=Path, default=None, help="Local .aab path (skips Gitea download)")
    parser.add_argument("--ipa", type=Path, default=None, help="Local .ipa path (skips Gitea download)")
    parser.add_argument(
        "--track",
        default="internal",
        choices=("internal", "alpha", "beta"),
        help="Google Play test track (default: internal; production is intentionally blocked here)",
    )
    parser.add_argument(
        "--draft",
        action="store_true",
        help="Upload Play release as draft instead of completed on the test track",
    )
    parser.add_argument(
        "--langs",
        nargs="+",
        default=list(DEFAULT_LOCALES),
        help="Locales for release notes (default: all 8 locales)",
    )
    parser.add_argument(
        "--no-release-notes",
        action="store_true",
        help="Skip attaching docs/release_notes.txt to the Play test release",
    )
    parser.add_argument(
        "--validate-only",
        action="store_true",
        help="Validate Play upload on Google's servers without committing",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Print plan without downloading or uploading anything",
    )
    parser.add_argument(
        "--gitea-server",
        default=os.environ.get("GITEA_SERVER", DEFAULT_GITEA_SERVER),
    )
    parser.add_argument(
        "--gitea-repo",
        default=os.environ.get("GITEA_REPO", DEFAULT_GITEA_REPO),
    )
    parser.add_argument(
        "--gitea-token",
        default=os.environ.get("GITEA_TOKEN"),
    )
    parser.add_argument(
        "--package",
        default=os.environ.get("GOOGLE_PLAY_PACKAGE", DEFAULT_PACKAGE),
    )
    parser.add_argument(
        "--service-account",
        type=Path,
        default=Path(os.environ["GOOGLE_PLAY_SERVICE_ACCOUNT_JSON"])
        if os.environ.get("GOOGLE_PLAY_SERVICE_ACCOUNT_JSON")
        else None,
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()

    notes_by_locale: dict[str, str] = {}
    if not args.no_release_notes:
        notes_by_locale = parse_release_notes(RELEASE_NOTES_PATH)
        for loc in args.langs:
            if loc not in notes_by_locale:
                print(f"ERROR: Missing <{loc}> block in {RELEASE_NOTES_PATH}", file=sys.stderr)
                return 2
            if len(notes_by_locale[loc]) > 500:
                print(f"ERROR: Play release note for {loc} exceeds 500 chars", file=sys.stderr)
                return 2

    aab_path = args.aab
    ipa_path = args.ipa
    apk_path: Path | None = None

    need_play = args.store in ("play", "all")
    need_apple = args.store in ("apple", "all")

    if args.dry_run:
        print("Test build upload plan:")
        print(f"  Store(s): {args.store}")
        if args.run_id:
            print(f"  Source: Gitea Actions run {args.run_id} ({args.gitea_server}/{args.gitea_repo})")
        if aab_path:
            print(f"  Local AAB: {aab_path}")
        if ipa_path:
            print(f"  Local IPA: {ipa_path}")
        if need_play:
            status = "draft" if args.draft else "completed"
            print(f"  Google Play: track='{args.track}', status='{status}', notes={len(notes_by_locale)} locale(s)")
        if need_apple:
            print("  Apple TestFlight: xcrun altool (runs on macOS; prints command on Linux)")
        print("Dry-run OK (no downloads or uploads made).")
        return 0

    wanted_artifacts: set[str] = set()
    if need_play and aab_path is None:
        wanted_artifacts.add("android")
    if need_apple and ipa_path is None:
        wanted_artifacts.add("ios")

    if wanted_artifacts:
        if not args.run_id:
            print(
                "ERROR: Pass --run-id <GITEA_RUN_ID> (or local --aab / --ipa paths).",
                file=sys.stderr,
            )
            return 2
        if not args.gitea_token:
            print(
                "ERROR: Missing GITEA_TOKEN. Add it to design/store/tools/stores.env "
                "or pass --gitea-token.",
                file=sys.stderr,
            )
            return 2
        dl_dir = APP_DIR / "dist" / "gitea" / args.run_id
        dl_aab, dl_apk, dl_ipa = download_gitea_artifacts(
            server=args.gitea_server,
            repo=args.gitea_repo,
            token=args.gitea_token,
            run_id=args.run_id,
            out_dir=dl_dir,
            wanted=wanted_artifacts,
        )
        aab_path = aab_path or dl_aab
        apk_path = dl_apk
        ipa_path = ipa_path or dl_ipa
        if apk_path:
            print(f"Downloaded APK (for sideload/GitHub Release): {apk_path}")

    if need_play:
        if aab_path is None:
            print("ERROR: No .aab found to upload to Google Play.", file=sys.stderr)
            return 2
        if args.service_account is None:
            print(
                "ERROR: Missing GOOGLE_PLAY_SERVICE_ACCOUNT_JSON in stores.env.",
                file=sys.stderr,
            )
            return 2
        upload_play_aab(
            package=args.package,
            service_account_json=args.service_account,
            aab_path=aab_path,
            track=args.track,
            status="draft" if args.draft else "completed",
            notes_by_locale=notes_by_locale,
            locales=args.langs,
            validate_only=args.validate_only,
        )

    if need_apple:
        if ipa_path is None:
            print("ERROR: No .ipa found to upload to TestFlight.", file=sys.stderr)
            return 2
        upload_ios_ipa(
            ipa_path=ipa_path,
            key_id=os.environ.get("APP_STORE_KEY_ID"),
            issuer_id=os.environ.get("APP_STORE_ISSUER_ID"),
            dry_run=args.dry_run,
        )

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
