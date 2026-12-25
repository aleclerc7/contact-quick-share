#!/usr/bin/env python3
"""Generate harmonized GitHub Pages web assets for Contact Quick Share.

Reads raw headless captures from `design/store/.build/raw/en-US/` and reuses
the backdrop, framing, font, and status-bar helpers in `build_store_assets.py`
to produce crisp, web-optimized images under `docs/assets/images/`:

- `og-banner.jpg` (1200x630): Open Graph / Twitter Card matching site palette
- `icon.png` (256x256): local favicon / header / footer icon copy
- `hero-*.webp` (824x1784): clean full-bleed screens for the hero phone stack
- `shot-*.webp` (960x1440, exact 9:13.5 / 2:3): studio-framed cards for the gallery
- `showcase-devices.webp` (1600x900, 16:9): tablet + phone multi-device showcase
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

SCRIPT_DIR = Path(__file__).resolve().parent
STORE_DIR = SCRIPT_DIR.parent
DESIGN_DIR = STORE_DIR.parent
APP_DIR = DESIGN_DIR.parent
DOCS_IMAGES_DIR = APP_DIR / "docs" / "assets" / "images"
RAW_EN_DIR = STORE_DIR / ".build" / "raw" / "en-US"
ICON_SRC = DESIGN_DIR / "icons" / "icon.png"

if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import build_store_assets as bsa  # noqa: E402

HERO_SIZE = (824, 1784)  # 2x native phone aspect ratio (412x892)
GALLERY_SIZE = (960, 1440)  # exact 9:13.5 (2:3) matching .shot-trigger in style.css
OG_SIZE = (1200, 630)  # standard Open Graph / Twitter summary_large_image
SHOWCASE_SIZE = (1600, 900)  # 16:9 tablet + phone multi-device showcase

HERO_SPECS = (
    ("hero-home.webp", "01-home.png", False),
    ("hero-qr-dark.webp", "02-qr-dark.png", True),
    ("hero-qr-branded.webp", "03-qr-branded.png", False),
)

# Balanced 3x2 grid pattern matching site colors (brand blue, midnight dark, studio light)
GALLERY_SPECS = (
    ("shot-home.webp", "01-home.png", "brand_blue", False),
    ("shot-qr-dark.webp", "02-qr-dark.png", "midnight_dark", True),
    ("shot-qr-branded.webp", "03-qr-branded.png", "studio_light", False),
    ("shot-selective-share.webp", "04-selective-share.png", "studio_light", False),
    ("shot-customize.webp", "05-customize.png", "brand_blue", False),
    ("shot-settings.webp", "06-settings.png", "midnight_dark", False),
)


def render_clean_phone_screen(
    raw_path: Path,
    *,
    size: tuple[int, int] = HERO_SIZE,
    dark_screen: bool = False,
) -> Image.Image:
    """Renders a clean full-bleed phone UI screenshot with crisp 9:41 status bar
    and bottom home-indicator pill — no outer bezel, no marketing text."""
    with Image.open(raw_path) as raw:
        screen = raw.convert("RGBA").resize(size, Image.Resampling.LANCZOS)
    return bsa.draw_status_bar_overlay(
        screen,
        top_pad_logical=34,
        bottom_pad_logical=18,
        dark_screen=dark_screen,
        has_island=True,
    ).convert("RGB")


def compose_gallery_card(
    raw_path: Path,
    out_path: Path,
    *,
    backdrop_style: str,
    dark_screen: bool,
) -> None:
    """Renders a 960x1440 (exact 2:3 / 9:13.5) studio-framed phone card with
    no redundant headline text and zero cropped UI edges."""
    w, h = GALLERY_SIZE
    canvas = bsa.make_studio_backdrop(GALLERY_SIZE, backdrop_style).convert("RGBA")

    with Image.open(raw_path) as raw:
        rw, rh = raw.size
        # Fit entire phone (including metallic rim & drop shadow) cleanly with balanced margins
        max_screen_h = int(round(h * 0.80))
        max_screen_w = int(round(w * 0.66))
        target_screen_w = min(max_screen_w, int(round(max_screen_h * (rw / rh))))
        framed = bsa.build_framed_device(
            raw,
            target_screen_w=target_screen_w,
            is_tablet=False,
            dark_screen=dark_screen,
            top_pad_logical=34,
            bottom_pad_logical=18,
            has_island=True,
        )

    fw, fh = framed.size
    paste_x = (w - fw) // 2
    paste_y = (h - fh) // 2 + 8
    canvas.paste(framed, (paste_x, paste_y), framed)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(out_path, "WEBP", quality=88, method=6)


def compose_og_banner(raw_phone_dir: Path, out_path: Path) -> None:
    """Renders 1200x630 Open Graph / Twitter Card harmonized with the website's
    dark navy (#090d16), electric blue (#389bff), and warm amber (#f5b027) tokens."""
    w, h = OG_SIZE
    bg = bsa.make_vertical_gradient(OG_SIZE, (9, 13, 22), (16, 26, 48))
    bg = bsa.add_radial_glow(bg, (w * 0.16, h * 0.08), w * 0.50, (56, 155, 255), 145)
    bg = bsa.add_radial_glow(bg, (w * 0.86, h * 0.78), w * 0.45, (245, 176, 39), 115)
    bg = bsa.add_radial_glow(bg, (w * 0.72, h * 0.25), w * 0.40, (30, 126, 245), 120)
    canvas = bg.convert("RGBA")

    # Right-side fanned 3-phone showcase mirroring the website hero stack
    def make_tilted(filename: str, width: int, dark: bool, angle: float) -> Image.Image:
        with Image.open(raw_phone_dir / filename) as raw:
            framed = bsa.build_framed_device(
                raw,
                target_screen_w=width,
                is_tablet=False,
                dark_screen=dark,
                top_pad_logical=34,
                bottom_pad_logical=18,
                has_island=True,
            )
        if angle == 0:
            return framed
        return framed.rotate(angle, resample=Image.Resampling.BICUBIC, expand=True)

    back_left = make_tilted("01-home.png", 198, False, 10)
    back_right = make_tilted("03-qr-branded.png", 198, False, -10)
    front = make_tilted("02-qr-dark.png", 224, True, 0)

    # Back phones positioned around center (x=895, y=338)
    canvas.paste(back_left, (658, 104), back_left)
    canvas.paste(back_right, (876, 104), back_right)
    canvas.paste(front, (766, 62), front)

    # Left safe-zone branding (x=66..630)
    draw = ImageDraw.Draw(canvas)

    # Icon badge + app title
    badge_size = 64
    bx, by = 68, 92
    glow_ring = Image.new("RGBA", OG_SIZE, (0, 0, 0, 0))
    ImageDraw.Draw(glow_ring).rounded_rectangle(
        (bx - 4, by - 4, bx + badge_size + 4, by + badge_size + 4),
        radius=18,
        fill=(56, 155, 255, 65),
    )
    glow_ring = glow_ring.filter(ImageFilter.GaussianBlur(radius=8))
    canvas = Image.alpha_composite(canvas, glow_ring)
    draw = ImageDraw.Draw(canvas)

    draw.rounded_rectangle(
        (bx - 2, by - 2, bx + badge_size + 2, by + badge_size + 2),
        radius=16,
        fill=(255, 255, 255, 28),
        outline=(255, 255, 255, 70),
        width=2,
    )
    icon_badge = bsa._rounded_icon_badge(badge_size, 14)
    canvas.paste(icon_badge, (bx, by), icon_badge)

    brand_font = bsa.load_font("bold", 26)
    draw.text(
        (bx + badge_size + 18, by + badge_size // 2),
        "Contact Quick Share",
        font=brand_font,
        fill=(238, 242, 249, 255),
        anchor="lm",
    )

    # Large hero headline echoing docs/index.html ("Share contacts in seconds")
    h1_font = bsa.load_font("extrabold", 58)
    draw.text((68, 206), "Share contacts", font=h1_font, fill=(255, 255, 255, 255), anchor="la")
    draw.text((68, 274), "in seconds via QR", font=h1_font, fill=(56, 155, 255, 255), anchor="la")

    sub_font = bsa.load_font("regular", 24)
    sub_lines = bsa.wrap_lines(
        draw,
        "Customizable vCard 3.0 codes for your business cards and device contacts.",
        sub_font,
        545,
    )
    sy = 372
    for line in sub_lines:
        draw.text((68, sy), line, font=sub_font, fill=(152, 166, 189, 255), anchor="la")
        sy += 34

    # Feature pill echoing website hero badge
    pill_font = bsa.load_font("semibold", 18)
    pill_text = "100% offline  •  Private  •  Open source  •  Free"
    pb = draw.textbbox((0, 0), pill_text, font=pill_font)
    pw = (pb[2] - pb[0]) + 40
    ph = 44
    px0, py0 = 68, 502
    draw.rounded_rectangle(
        (px0, py0, px0 + pw, py0 + ph),
        radius=22,
        fill=(19, 28, 46, 235),
        outline=(255, 255, 255, 42),
        width=1,
    )
    draw.text((px0 + pw // 2, py0 + ph // 2), pill_text, font=pill_font, fill=(226, 234, 246, 255), anchor="mm")

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(
        out_path,
        "JPEG",
        quality=92,
        subsampling=0,
        optimize=True,
    )


def compose_multi_device_showcase(raw_en_dir: Path, out_path: Path) -> None:
    """Renders 1600x900 16:9 tablet + phone studio showcase mirroring Bible Index."""
    tablet_path = raw_en_dir / "tablet10" / "01-home.png"
    phone_path = raw_en_dir / "phone" / "02-qr-dark.png"
    w, h = SHOWCASE_SIZE
    canvas = bsa.make_studio_backdrop(SHOWCASE_SIZE, "brand_blue").convert("RGBA")

    with Image.open(tablet_path) as tablet_raw:
        tablet_framed = bsa.build_framed_device(
            tablet_raw,
            target_screen_w=1020,
            is_tablet=True,
            dark_screen=False,
            top_pad_logical=22,
            bottom_pad_logical=12,
            has_island=False,
        )
    with Image.open(phone_path) as phone_raw:
        phone_framed = bsa.build_framed_device(
            phone_raw,
            target_screen_w=325,
            is_tablet=False,
            dark_screen=True,
            top_pad_logical=34,
            bottom_pad_logical=18,
            has_island=True,
        )

    tw, th = tablet_framed.size
    pw, ph = phone_framed.size
    canvas.paste(tablet_framed, (12, (h - th) // 2 + 4), tablet_framed)
    canvas.paste(phone_framed, (w - pw - 58, (h - ph) // 2 + 12), phone_framed)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(out_path, "WEBP", quality=88, method=6)


def build_web_assets(raw_en_dir: Path, out_dir: Path) -> None:
    phone_dir = raw_en_dir / "phone"
    if not phone_dir.is_dir():
        raise FileNotFoundError(f"Missing English phone raw captures: {phone_dir}")

    out_dir.mkdir(parents=True, exist_ok=True)

    # 1. Local favicon / header / footer icon (256x256 PNG)
    icon_out = out_dir / "icon.png"
    with Image.open(ICON_SRC) as icon:
        icon.convert("RGBA").resize((256, 256), Image.Resampling.LANCZOS).save(
            icon_out, "PNG", optimize=True
        )
    print(f"Generated {icon_out.relative_to(APP_DIR)} (256x256)")

    # 2. Harmonized dark-palette Open Graph / Twitter Card (1200x630 JPG)
    og_out = out_dir / "og-banner.jpg"
    compose_og_banner(phone_dir, og_out)
    print(f"Generated {og_out.relative_to(APP_DIR)} (1200x630)")

    # 3. Clean full-bleed hero screens (824x1784 WebP)
    for out_name, raw_name, is_dark in HERO_SPECS:
        out_path = out_dir / out_name
        screen = render_clean_phone_screen(phone_dir / raw_name, dark_screen=is_dark)
        screen.save(out_path, "WEBP", quality=90, method=6)
        print(f"Generated {out_path.relative_to(APP_DIR)} ({HERO_SIZE[0]}x{HERO_SIZE[1]})")

    # 4. Studio-framed gallery cards (960x1440 exact 9:13.5 / 2:3 WebP)
    for out_name, raw_name, backdrop, is_dark in GALLERY_SPECS:
        out_path = out_dir / out_name
        compose_gallery_card(
            phone_dir / raw_name,
            out_path,
            backdrop_style=backdrop,
            dark_screen=is_dark,
        )
        print(f"Generated {out_path.relative_to(APP_DIR)} ({GALLERY_SIZE[0]}x{GALLERY_SIZE[1]})")

    # 5. Multi-device tablet + phone 16:9 showcase (when tablet10 capture is present)
    if (raw_en_dir / "tablet10" / "01-home.png").is_file():
        showcase_out = out_dir / "showcase-devices.webp"
        compose_multi_device_showcase(raw_en_dir, showcase_out)
        print(f"Generated {showcase_out.relative_to(APP_DIR)} (1600x900)")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Build harmonized GitHub Pages images under docs/assets/images/."
    )
    parser.add_argument(
        "--raw-dir",
        type=Path,
        default=RAW_EN_DIR,
        help="Path to raw English captures (default: design/store/.build/raw/en-US)",
    )
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=DOCS_IMAGES_DIR,
        help="Output directory (default: docs/assets/images)",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    build_web_assets(args.raw_dir.resolve(), args.out_dir.resolve())
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
