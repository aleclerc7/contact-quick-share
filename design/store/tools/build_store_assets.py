#!/usr/bin/env python3
"""Compose localized Google Play, Apple App Store & web graphic assets for Contact Quick Share.

Reads raw headless screenshots captured by `tool/store/capture_mobile_store_test.dart`,
renders Store App Icons, localized Google Play Feature Graphics (1024x500), and
framed phone & tablet screenshots (all RGB PNGs with NO alpha channel), optionally
updates the website/README JPEGs in `design/google-play/`, and verifies strict
compliance with Google Play and Apple App Store specifications.
"""

from __future__ import annotations

import argparse
from concurrent.futures import ProcessPoolExecutor
import json
import os
import sys
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageStat

SCRIPT_DIR = Path(__file__).resolve().parent
STORE_DIR = SCRIPT_DIR.parent
DESIGN_DIR = STORE_DIR.parent
APP_DIR = DESIGN_DIR.parent

RAW_DIR = STORE_DIR / ".build" / "raw"
COPY_JSON = STORE_DIR / "store-copy.json"
ICON_SRC = DESIGN_DIR / "icons" / "icon.png"
LEGACY_WEB_DIR = DESIGN_DIR / "google-play"

LOCALES = (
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

# Slide backdrop styles keyed by slide id.
SLIDE_THEMES: dict[str, str] = {
    "01-home": "brand_blue",
    "02-qr-dark": "midnight_dark",
    "03-qr-branded": "studio_light",
    "04-selective-share": "studio_light",
    "05-customize": "brand_blue",
    "06-settings": "studio_light",
}

# Which raw slides are dark-mode screens (controls status bar ink color).
DARK_SCREEN_SLIDES = {"02-qr-dark"}

# Store output specs: (store_subdir, raw_target_id, out_folder, (width, height), is_tablet, top_pad_logical, bottom_pad_logical, has_island)
SCREENSHOT_SPECS: list[tuple[str, str, str, tuple[int, int], bool, int, int, bool]] = [
    ("google-play", "phone", "phone", (1080, 1920), False, 34, 18, True),
    ("google-play", "tablet7", "tablet-7in", (1920, 1080), True, 22, 12, False),
    ("google-play", "tablet10", "tablet-10in", (2560, 1440), True, 22, 12, False),
    ("apple-app-store", "phone", "iphone-6.9", (1320, 2868), False, 34, 18, True),
    ("apple-app-store", "ipad", "ipad-13", (2752, 2064), True, 24, 16, False),
]

# Legacy website / README filenames under design/google-play/ kept in sync with en-US phone slides
# so docs/index.html and README.md automatically stay up to date.
WEB_SLIDE_MAP: dict[str, str] = {
    "Screen 1.jpg": "01-home",
    "Screen 5.jpg": "02-qr-dark",
    "Screen 9.jpg": "03-qr-branded",
    "Screen 4.jpg": "04-selective-share",
    "Screen 6.jpg": "05-customize",
    "Screen 3.jpg": "06-settings",
}

FONT_CANDIDATES: dict[str, list[Path]] = {
    "regular": [
        Path("/usr/share/fonts/truetype/inter-zorin-os/Inter-Regular.ttf"),
        Path.home() / ".local/share/fonts/IBMPlexSans-Regular.otf",
        Path("/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf"),
        Path("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"),
    ],
    "semibold": [
        Path("/usr/share/fonts/truetype/inter-zorin-os/Inter-SemiBold.ttf"),
        Path.home() / ".local/share/fonts/IBMPlexSans-SemiBold.otf",
        Path("/usr/share/fonts/truetype/noto/NotoSans-SemiBold.ttf"),
        Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"),
    ],
    "bold": [
        Path("/usr/share/fonts/truetype/inter-zorin-os/Inter-Bold.ttf"),
        Path.home() / ".local/share/fonts/IBMPlexSans-Bold.otf",
        Path("/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf"),
        Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"),
    ],
    "extrabold": [
        Path("/usr/share/fonts/truetype/inter-zorin-os/Inter-ExtraBold.ttf"),
        Path("/usr/share/fonts/truetype/inter-zorin-os/Inter-Bold.ttf"),
        Path.home() / ".local/share/fonts/IBMPlexSans-Bold.otf",
        Path("/usr/share/fonts/truetype/noto/NotoSans-ExtraBold.ttf"),
        Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"),
    ],
}

_FONT_CACHE: dict[tuple[str, int], ImageFont.FreeTypeFont] = {}


def load_font(weight: str, size: int) -> ImageFont.FreeTypeFont:
    key = (weight, size)
    cached = _FONT_CACHE.get(key)
    if cached is not None:
        return cached
    for candidate in FONT_CANDIDATES[weight]:
        if candidate.is_file():
            font = ImageFont.truetype(str(candidate), size=size)
            _FONT_CACHE[key] = font
            return font
    raise FileNotFoundError(
        f"No suitable system font found for weight={weight}. Checked: "
        + ", ".join(str(p) for p in FONT_CANDIDATES[weight])
    )


def lerp(a: int, b: int, t: float) -> int:
    return int(round(a + (b - a) * t))


def lerp_color(
    c1: tuple[int, int, int],
    c2: tuple[int, int, int],
    t: float,
) -> tuple[int, int, int]:
    return (lerp(c1[0], c2[0], t), lerp(c1[1], c2[1], t), lerp(c1[2], c2[2], t))


def make_vertical_gradient(
    size: tuple[int, int],
    top: tuple[int, int, int],
    bottom: tuple[int, int, int],
) -> Image.Image:
    w, h = size
    strip = Image.new("RGB", (1, h))
    pixels = strip.load()
    for y in range(h):
        t = y / max(1, h - 1)
        pixels[0, y] = lerp_color(top, bottom, t)
    return strip.resize((w, h), Image.Resampling.BILINEAR)


def add_radial_glow(
    canvas: Image.Image,
    center: tuple[float, float],
    radius_px: float,
    color: tuple[int, int, int],
    alpha: int,
) -> Image.Image:
    w, h = canvas.size
    sw, sh = max(64, w // 4), max(64, h // 4)
    cx, cy = center[0] / 4.0, center[1] / 4.0
    sr = max(8.0, radius_px / 4.0)
    glow = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(glow)
    steps = 18
    for i in range(steps, 0, -1):
        frac = i / steps
        r = sr * frac
        a = int(alpha * ((1.0 - frac) ** 1.7) * 0.35)
        if a <= 0:
            continue
        draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(*color, a))
    glow = glow.filter(ImageFilter.GaussianBlur(radius=max(6, int(sr * 0.18))))
    glow_full = glow.resize((w, h), Image.Resampling.BICUBIC)
    out = Image.alpha_composite(canvas.convert("RGBA"), glow_full)
    return out.convert("RGB")


def make_studio_backdrop(size: tuple[int, int], style: str) -> Image.Image:
    w, h = size
    if style == "brand_blue":
        bg = make_vertical_gradient(size, (12, 26, 58), (20, 99, 230))
        bg = add_radial_glow(bg, (w * 0.16, h * 0.16), w * 0.56, (112, 192, 255), 150)
        bg = add_radial_glow(bg, (w * 0.88, h * 0.82), w * 0.52, (245, 176, 39), 110)
        return bg
    if style == "midnight_dark":
        bg = make_vertical_gradient(size, (9, 13, 22), (19, 31, 56))
        bg = add_radial_glow(bg, (w * 0.22, h * 0.15), w * 0.55, (56, 155, 255), 130)
        bg = add_radial_glow(bg, (w * 0.86, h * 0.78), w * 0.48, (245, 176, 39), 85)
        return bg
    # studio_light
    bg = make_vertical_gradient(size, (246, 248, 252), (235, 242, 251))
    bg = add_radial_glow(bg, (w * 0.14, h * 0.18), w * 0.62, (150, 206, 255), 175)
    bg = add_radial_glow(bg, (w * 0.88, h * 0.24), w * 0.54, (252, 214, 146), 165)
    bg = add_radial_glow(bg, (w * 0.50, h * 0.90), w * 0.58, (188, 234, 218), 145)
    return bg


def draw_status_bar_overlay(
    screen_rgba: Image.Image,
    *,
    top_pad_logical: int,
    bottom_pad_logical: int,
    dark_screen: bool,
    has_island: bool,
) -> Image.Image:
    """Draws a crisp minimal OS status bar in the top safe-area inset and a
    home-indicator pill in the bottom safe-area inset."""
    w, h = screen_rgba.size
    scale = (w / 412.0) if (w < h) else (h / 720.0)

    top_h = max(
        int(round(w * (top_pad_logical / (412.0 if w < h else 1080.0)))),
        int(26 * scale),
    )
    bottom_h = max(
        int(round(w * (bottom_pad_logical / (412.0 if w < h else 1080.0)))),
        int(14 * scale),
    )

    overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)

    fg = (238, 243, 251, 235) if dark_screen else (15, 23, 42, 230)
    fg_soft = (238, 243, 251, 125) if dark_screen else (15, 23, 42, 110)

    # Time "9:41" on the left
    font_size = max(12, int(round(13.5 * scale)))
    time_font = load_font("semibold", font_size)
    time_y = int(round(top_h * 0.48))
    time_x = int(round((24 if w < h else 22) * scale))
    draw.text((time_x, time_y), "9:41", font=time_font, fill=fg, anchor="lm")

    # Optional slim camera pill on phones
    if has_island and w < h:
        pill_w = int(round(78 * scale))
        pill_h = int(round(18 * scale))
        px0 = (w - pill_w) // 2
        py0 = max(4, (top_h - pill_h) // 2)
        draw.rounded_rectangle(
            (px0, py0, px0 + pill_w, py0 + pill_h),
            radius=pill_h // 2,
            fill=(14, 18, 28, 255),
        )
        lens_r = max(2, int(round(3.5 * scale)))
        lx = px0 + pill_w - int(round(13 * scale))
        ly = py0 + pill_h // 2
        draw.ellipse(
            (lx - lens_r, ly - lens_r, lx + lens_r, ly + lens_r),
            fill=(36, 48, 76, 255),
        )

    # Right-side status icons: cellular bars + battery
    right_margin = int(round((22 if w < h else 20) * scale))
    rx = w - right_margin

    bat_w = int(round(22 * scale))
    bat_h = int(round(11 * scale))
    bx0 = rx - bat_w
    by0 = time_y - bat_h // 2
    draw.rounded_rectangle(
        (bx0, by0, bx0 + bat_w - int(2 * scale), by0 + bat_h),
        radius=max(2, int(round(3 * scale))),
        outline=fg,
        width=max(1, int(round(1.3 * scale))),
    )
    pad_b = max(2, int(round(2.2 * scale)))
    draw.rounded_rectangle(
        (bx0 + pad_b, by0 + pad_b, bx0 + bat_w - int(2 * scale) - pad_b, by0 + bat_h - pad_b),
        radius=max(1, int(round(1.2 * scale))),
        fill=fg,
    )
    nub_w = max(1, int(round(1.8 * scale)))
    nub_h = max(3, int(round(4.5 * scale)))
    draw.rectangle(
        (
            bx0 + bat_w - int(1.5 * scale),
            time_y - nub_h // 2,
            bx0 + bat_w - int(1.5 * scale) + nub_w,
            time_y + nub_h // 2,
        ),
        fill=fg,
    )

    sig_gap = int(round(8 * scale))
    sig_right = bx0 - sig_gap
    bar_w = max(2, int(round(2.4 * scale)))
    bar_space = max(1, int(round(1.6 * scale)))
    for i in range(4):
        bh = int(round((4.0 + i * 2.1) * scale))
        bx = sig_right - (4 - i) * (bar_w + bar_space)
        by = time_y + int(round(5 * scale)) - bh
        draw.rounded_rectangle(
            (bx, by, bx + bar_w, by + bh),
            radius=max(1, bar_w // 2),
            fill=fg,
        )

    # Bottom home-indicator bar inside bottom safe-area inset
    ind_w = int(round(w * (0.32 if w < h else 0.16)))
    ind_h = max(3, int(round(4.2 * scale)))
    ix0 = (w - ind_w) // 2
    iy0 = h - max(ind_h + 4, int(round(bottom_h * 0.45)) + ind_h // 2)
    draw.rounded_rectangle(
        (ix0, iy0, ix0 + ind_w, iy0 + ind_h),
        radius=ind_h // 2,
        fill=fg_soft,
    )

    return Image.alpha_composite(screen_rgba, overlay)


def build_framed_device(
    raw_img: Image.Image,
    *,
    target_screen_w: int,
    is_tablet: bool,
    dark_screen: bool,
    top_pad_logical: int,
    bottom_pad_logical: int,
    has_island: bool,
) -> Image.Image:
    """Renders a sleek 2x-supersampled device frame around `raw_img` with soft shadow."""
    ss = 2
    rw, rh = raw_img.size
    sw = target_screen_w * ss
    sh = int(round(sw * (rh / rw)))

    screen_rgba = raw_img.convert("RGBA").resize((sw, sh), Image.Resampling.LANCZOS)
    screen_rgba = draw_status_bar_overlay(
        screen_rgba,
        top_pad_logical=top_pad_logical,
        bottom_pad_logical=bottom_pad_logical,
        dark_screen=dark_screen,
        has_island=has_island,
    )

    bezel = int(round((sw * 0.032) if not is_tablet else (sw * 0.022)))
    outer_rim = max(2, int(round(bezel * 0.18)))
    screen_radius = int(round((sw * 0.095) if not is_tablet else (sw * 0.034)))
    body_radius = screen_radius + bezel

    body_w = sw + bezel * 2
    body_h = sh + bezel * 2

    screen_mask = Image.new("L", (sw, sh), 0)
    ImageDraw.Draw(screen_mask).rounded_rectangle(
        (0, 0, sw - 1, sh - 1),
        radius=screen_radius,
        fill=255,
    )
    masked_screen = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    masked_screen.paste(screen_rgba, (0, 0), screen_mask)

    chassis = Image.new("RGBA", (body_w, body_h), (0, 0, 0, 0))
    cdraw = ImageDraw.Draw(chassis)
    # Outer metallic rim
    cdraw.rounded_rectangle(
        (0, 0, body_w - 1, body_h - 1),
        radius=body_radius,
        fill=(68, 80, 102, 255),
    )
    # Inner dark bezel
    cdraw.rounded_rectangle(
        (outer_rim, outer_rim, body_w - 1 - outer_rim, body_h - 1 - outer_rim),
        radius=max(4, body_radius - outer_rim),
        fill=(14, 19, 30, 255),
    )
    chassis.paste(masked_screen, (bezel, bezel), masked_screen)

    if is_tablet:
        cam_r = max(3, int(round(bezel * 0.22)))
        cx = body_w // 2
        cy = bezel // 2
        cdraw = ImageDraw.Draw(chassis)
        cdraw.ellipse((cx - cam_r, cy - cam_r, cx + cam_r, cy + cam_r), fill=(36, 46, 66, 255))

    final_w = body_w // ss
    final_h = body_h // ss
    device_1x = chassis.resize((final_w, final_h), Image.Resampling.LANCZOS)

    pad_x = max(24, int(round(final_w * 0.08)))
    pad_top = max(18, int(round(final_h * 0.04)))
    pad_bot = max(36, int(round(final_h * 0.07)))
    out_w = final_w + pad_x * 2
    out_h = final_h + pad_top + pad_bot

    shadow = Image.new("RGBA", (out_w, out_h), (0, 0, 0, 0))
    alpha_mask = device_1x.getchannel("A")
    shadow_tint = Image.new("RGBA", (final_w, final_h), (8, 15, 34, 96))
    shadow.paste(
        shadow_tint,
        (pad_x, pad_top + max(10, int(round(final_h * 0.015)))),
        alpha_mask,
    )
    shadow = shadow.filter(
        ImageFilter.GaussianBlur(radius=max(14, int(round(final_w * 0.032))))
    )
    shadow.paste(device_1x, (pad_x, pad_top), device_1x)
    return shadow


def wrap_lines(
    draw: ImageDraw.ImageDraw,
    text: str,
    font: ImageFont.FreeTypeFont,
    max_width: int,
) -> list[str]:
    words = text.split()
    if not words:
        return []
    lines: list[str] = []
    current = words[0]
    for word in words[1:]:
        candidate = f"{current} {word}"
        bbox = draw.textbbox((0, 0), candidate, font=font)
        if (bbox[2] - bbox[0]) <= max_width:
            current = candidate
        else:
            lines.append(current)
            current = word
    lines.append(current)
    return lines


def compose_screenshot_slide(
    *,
    raw_path: Path,
    out_path: Path,
    canvas_size: tuple[int, int],
    slide_id: str,
    copy_entry: dict[str, str],
    is_tablet: bool,
    top_pad_logical: int,
    bottom_pad_logical: int,
    has_island: bool,
) -> None:
    w, h = canvas_size
    style = SLIDE_THEMES[slide_id]
    canvas = make_studio_backdrop((w, h), style)
    draw = ImageDraw.Draw(canvas)

    is_light_bg = style == "studio_light"
    title_color = (15, 23, 42) if is_light_bg else (255, 255, 255)
    sub_color = (71, 85, 105) if is_light_bg else (214, 229, 250)
    if style == "studio_light":
        pill_bg = (221, 236, 255)
        pill_fg = (20, 99, 230)
    elif style == "midnight_dark":
        pill_bg = (31, 45, 74)
        pill_fg = (245, 176, 39)
    else:
        pill_bg = (255, 255, 255)
        pill_fg = (224, 238, 255)

    badge_text = copy_entry["badge"]
    headline = copy_entry["tabletTitle" if is_tablet else "phoneTitle"]
    subtitle = copy_entry["tabletSubtitle" if is_tablet else "phoneSubtitle"]
    dark_screen = slide_id in DARK_SCREEN_SLIDES

    if not is_tablet:
        top_margin = int(round(h * 0.048))
        badge_font = load_font("bold", max(18, int(round(w * 0.024))))
        title_font = load_font("extrabold", max(36, int(round(w * 0.058))))
        sub_font = load_font("regular", max(22, int(round(w * 0.032))))
        max_text_w = int(round(w * 0.86))

        bb = draw.textbbox((0, 0), badge_text, font=badge_font)
        bw = (bb[2] - bb[0]) + int(round(w * 0.068))
        bh = (bb[3] - bb[1]) + int(round(h * 0.017))
        bx0 = (w - bw) // 2
        by0 = top_margin
        if style == "brand_blue":
            overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            od = ImageDraw.Draw(overlay)
            od.rounded_rectangle(
                (bx0, by0, bx0 + bw, by0 + bh),
                radius=bh // 2,
                fill=(255, 255, 255, 36),
            )
            canvas = Image.alpha_composite(canvas.convert("RGBA"), overlay).convert("RGB")
            draw = ImageDraw.Draw(canvas)
        else:
            draw.rounded_rectangle((bx0, by0, bx0 + bw, by0 + bh), radius=bh // 2, fill=pill_bg)
        draw.text((w // 2, by0 + bh // 2), badge_text, font=badge_font, fill=pill_fg, anchor="mm")

        y_cursor = by0 + bh + int(round(h * 0.022))
        title_lines = wrap_lines(draw, headline, title_font, max_text_w)
        line_h = int(round(title_font.size * 1.14))
        for line in title_lines:
            draw.text((w // 2, y_cursor), line, font=title_font, fill=title_color, anchor="ma")
            y_cursor += line_h

        y_cursor += int(round(h * 0.012))
        sub_lines = wrap_lines(draw, subtitle, sub_font, max_text_w)
        sub_lh = int(round(sub_font.size * 1.24))
        for line in sub_lines:
            draw.text((w // 2, y_cursor), line, font=sub_font, fill=sub_color, anchor="ma")
            y_cursor += sub_lh

        header_bottom = y_cursor + int(round(h * 0.020))
        avail_h = h - header_bottom - int(round(h * 0.018))
        raw_img = Image.open(raw_path)
        rw, rh = raw_img.size
        max_screen_w = int(round(w * 0.78))
        max_screen_h = int(round(avail_h * 0.92))
        target_screen_w = min(max_screen_w, int(round(max_screen_h * (rw / rh))))

        framed = build_framed_device(
            raw_img,
            target_screen_w=target_screen_w,
            is_tablet=False,
            dark_screen=dark_screen,
            top_pad_logical=top_pad_logical,
            bottom_pad_logical=bottom_pad_logical,
            has_island=has_island,
        )
        fw, fh = framed.size
        paste_x = (w - fw) // 2
        paste_y = header_bottom + max(0, (avail_h - fh) // 2)
        rgba_canvas = canvas.convert("RGBA")
        rgba_canvas.paste(framed, (paste_x, paste_y), framed)
        final_rgb = rgba_canvas.convert("RGB")
    else:
        aspect = w / h
        top_margin = int(round(h * (0.045 if aspect > 1.5 else 0.048)))
        badge_font = load_font("bold", max(18, int(round(h * 0.023))))
        title_font = load_font("extrabold", max(34, int(round(h * 0.050))))
        sub_font = load_font("regular", max(20, int(round(h * 0.028))))
        max_text_w = int(round(w * 0.86))

        bb = draw.textbbox((0, 0), badge_text, font=badge_font)
        bw = (bb[2] - bb[0]) + int(round(h * 0.068))
        bh = (bb[3] - bb[1]) + int(round(h * 0.024))
        bx0 = (w - bw) // 2
        by0 = top_margin
        if style == "brand_blue":
            overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            od = ImageDraw.Draw(overlay)
            od.rounded_rectangle(
                (bx0, by0, bx0 + bw, by0 + bh),
                radius=bh // 2,
                fill=(255, 255, 255, 36),
            )
            canvas = Image.alpha_composite(canvas.convert("RGBA"), overlay).convert("RGB")
            draw = ImageDraw.Draw(canvas)
        else:
            draw.rounded_rectangle((bx0, by0, bx0 + bw, by0 + bh), radius=bh // 2, fill=pill_bg)
        draw.text((w // 2, by0 + bh // 2), badge_text, font=badge_font, fill=pill_fg, anchor="mm")

        y_cursor = by0 + bh + int(round(h * 0.022))
        title_lines = wrap_lines(draw, headline, title_font, max_text_w)
        line_h = int(round(title_font.size * 1.14))
        for line in title_lines:
            draw.text((w // 2, y_cursor), line, font=title_font, fill=title_color, anchor="ma")
            y_cursor += line_h

        y_cursor += int(round(h * 0.008))
        sub_lines = wrap_lines(draw, subtitle, sub_font, max_text_w)
        sub_lh = int(round(sub_font.size * 1.22))
        for line in sub_lines:
            draw.text((w // 2, y_cursor), line, font=sub_font, fill=sub_color, anchor="ma")
            y_cursor += sub_lh

        header_bottom = y_cursor + int(round(h * 0.014))
        avail_h = h - header_bottom - int(round(h * 0.022))
        raw_img = Image.open(raw_path)
        rw, rh = raw_img.size
        max_screen_w = int(round(w * (0.82 if aspect > 1.5 else 0.86)))
        max_screen_h = int(round(avail_h * 0.90))
        target_screen_w = min(max_screen_w, int(round(max_screen_h * (rw / rh))))

        framed = build_framed_device(
            raw_img,
            target_screen_w=target_screen_w,
            is_tablet=True,
            dark_screen=dark_screen,
            top_pad_logical=top_pad_logical,
            bottom_pad_logical=bottom_pad_logical,
            has_island=False,
        )
        fw, fh = framed.size
        paste_x = (w - fw) // 2
        paste_y = header_bottom + max(0, (avail_h - fh) // 2)
        rgba_canvas = canvas.convert("RGBA")
        rgba_canvas.paste(framed, (paste_x, paste_y), framed)
        final_rgb = rgba_canvas.convert("RGB")

    out_path.parent.mkdir(parents=True, exist_ok=True)
    final_rgb.save(out_path, "PNG", optimize=True)


def _rounded_icon_badge(size_px: int, radius_px: int) -> Image.Image:
    """Renders the full-bleed app icon clipped to a crisp squircle with soft drop shadow."""
    ss = 2
    s = size_px * ss
    r = radius_px * ss
    icon = Image.open(ICON_SRC).convert("RGBA").resize((s, s), Image.Resampling.LANCZOS)
    mask = Image.new("L", (s, s), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, s - 1, s - 1), radius=r, fill=255)
    clipped = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    clipped.paste(icon, (0, 0), mask)
    return clipped.resize((size_px, size_px), Image.Resampling.LANCZOS)


def compose_feature_graphic(
    copy_fg: dict[str, str],
    raw_qr_path: Path,
    out_path: Path,
) -> None:
    """Renders 1024x500 RGB PNG Feature Graphic matching the brand aurora design."""
    w, h = 1024, 500
    canvas = Image.new("RGB", (w, h), (246, 248, 252))
    canvas = add_radial_glow(canvas, (w * 0.10, h * 0.12), w * 0.54, (140, 200, 255), 225)
    canvas = add_radial_glow(canvas, (w * 0.88, h * 0.14), w * 0.52, (252, 212, 140), 215)
    canvas = add_radial_glow(canvas, (w * 0.52, h * 0.96), w * 0.56, (186, 224, 255), 185)
    canvas = add_radial_glow(canvas, (w * 0.42, h * 0.46), w * 0.45, (255, 255, 255), 160)

    # Right-side tilted framed phone showcasing crisp full-screen dark QR code
    raw_qr = Image.open(raw_qr_path)
    framed = build_framed_device(
        raw_qr,
        target_screen_w=266,
        is_tablet=False,
        dark_screen=True,
        top_pad_logical=34,
        bottom_pad_logical=18,
        has_island=True,
    )
    tilted = framed.rotate(-11, resample=Image.Resampling.BICUBIC, expand=True)
    rgba_canvas = canvas.convert("RGBA")
    rgba_canvas.paste(tilted, (618, 26), tilted)

    # Left safe zone branding (x=60..585, y=64..436)
    draw = ImageDraw.Draw(rgba_canvas)

    badge_size = 68
    badge_x, badge_y = 60, 74
    # Subtle outer border ring behind icon badge
    draw.rounded_rectangle(
        (badge_x - 3, badge_y - 3, badge_x + badge_size + 3, badge_y + badge_size + 3),
        radius=19,
        fill=(255, 255, 255, 240),
        outline=(214, 226, 242, 255),
        width=2,
    )
    icon_badge = _rounded_icon_badge(badge_size, 16)
    rgba_canvas.paste(icon_badge, (badge_x, badge_y), icon_badge)

    # Fit title cleanly next to icon badge without crowding the tilted phone
    title_x = badge_x + badge_size + 18
    max_title_w = 595 - title_x
    title_size = 44
    title_font = load_font("extrabold", title_size)
    while title_size > 30:
        tb = draw.textbbox((0, 0), copy_fg["title"], font=title_font)
        if (tb[2] - tb[0]) <= max_title_w:
            break
        title_size -= 2
        title_font = load_font("extrabold", title_size)

    draw.text(
        (title_x, badge_y + badge_size // 2 - 2),
        copy_fg["title"],
        font=title_font,
        fill=(15, 23, 42, 255),
        anchor="lm",
    )

    # Tagline in Brand Blue (#1463E6)
    tag_font = load_font("semibold", 27)
    max_tag_w = 525
    tag_lines = wrap_lines(draw, copy_fg["tagline"], tag_font, max_tag_w)
    tag_y = 190
    tag_lh = int(round(tag_font.size * 1.34))
    for line in tag_lines:
        draw.text((60, tag_y), line, font=tag_font, fill=(20, 99, 230, 255), anchor="la")
        tag_y += tag_lh

    # Bottom safe-zone pill
    pillar_size = 17
    pillar_font = load_font("semibold", pillar_size)
    pillar_text = copy_fg["pillars"]
    max_pillar_w = 520
    while pillar_size > 13:
        pb = draw.textbbox((0, 0), pillar_text, font=pillar_font)
        if (pb[2] - pb[0]) + 32 <= max_pillar_w:
            break
        pillar_size -= 1
        pillar_font = load_font("semibold", pillar_size)

    pb = draw.textbbox((0, 0), pillar_text, font=pillar_font)
    pw = (pb[2] - pb[0]) + 32
    ph = 38
    px0, py0 = 60, 386
    draw.rounded_rectangle(
        (px0, py0, px0 + pw, py0 + ph),
        radius=19,
        fill=(255, 255, 255, 224),
        outline=(214, 226, 242, 255),
        width=1,
    )
    draw.text(
        (px0 + pw // 2, py0 + ph // 2),
        pillar_text,
        font=pillar_font,
        fill=(71, 85, 105, 255),
        anchor="mm",
    )

    out_path.parent.mkdir(parents=True, exist_ok=True)
    rgba_canvas.convert("RGB").save(out_path, "PNG", optimize=True)


def compose_store_icon(size_px: int, out_path: Path) -> None:
    """Renders full-bleed opaque RGB PNG store icon with NO alpha channel."""
    bg = Image.new("RGB", (size_px, size_px), (255, 255, 255))
    icon = Image.open(ICON_SRC).convert("RGBA")
    scaled = icon.resize((size_px, size_px), Image.Resampling.LANCZOS)
    bg.paste(scaled, (0, 0), scaled)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    bg.save(out_path, "PNG", optimize=True)


def sync_web_assets(*, feature_graphic_only: bool = False) -> None:
    """Syncs clean, full-bleed phone screenshots and the banner into design/google-play/
    so docs/index.html and README.md stay sharp and harmonized without duplicate store headlines."""
    LEGACY_WEB_DIR.mkdir(parents=True, exist_ok=True)

    fg_src = STORE_DIR / "google-play" / "en-US" / "feature-graphic-1024x500.png"
    if fg_src.is_file():
        banner_dst = LEGACY_WEB_DIR / "Banner.jpg"
        with Image.open(fg_src) as im:
            im.convert("RGB").save(
                banner_dst,
                "JPEG",
                quality=94,
                subsampling=0,
                optimize=True,
            )
        print(f"Synced web/README banner: {banner_dst.relative_to(APP_DIR)}")

    if feature_graphic_only:
        return

    raw_en_phone_dir = RAW_DIR / "en-US" / "phone"
    synced = 0
    for jpg_name, slide_id in WEB_SLIDE_MAP.items():
        src = raw_en_phone_dir / f"{slide_id}.png"
        if not src.is_file():
            continue
        dst = LEGACY_WEB_DIR / jpg_name
        with Image.open(src) as raw:
            screen = raw.convert("RGBA").resize((824, 1784), Image.Resampling.LANCZOS)
        screen = draw_status_bar_overlay(
            screen,
            top_pad_logical=34,
            bottom_pad_logical=18,
            dark_screen=(slide_id in DARK_SCREEN_SLIDES),
            has_island=True,
        )
        screen.convert("RGB").save(
            dst,
            "JPEG",
            quality=92,
            subsampling=0,
            optimize=True,
        )
        synced += 1
    if synced:
        print(
            f"Synced {synced} clean web/README screenshots in {LEGACY_WEB_DIR.relative_to(APP_DIR)}"
        )


def _slide_worker(kwargs: dict[str, Any]) -> str:
    compose_screenshot_slide(**kwargs)
    return str(kwargs["out_path"].relative_to(STORE_DIR))


def _feature_graphic_worker(args_tuple: tuple[dict[str, str], Path, Path]) -> str:
    copy_fg, qr_raw, fg_out = args_tuple
    compose_feature_graphic(copy_fg, qr_raw, fg_out)
    return str(fg_out.relative_to(STORE_DIR))


def build_all(
    copy_data: dict[str, Any],
    langs: list[str],
    targets: list[str],
    *,
    feature_graphic_only: bool = False,
    sync_web: bool = True,
    jobs: int | None = None,
) -> None:
    if not feature_graphic_only:
        compose_store_icon(512, STORE_DIR / "google-play" / "icon-512x512.png")
        compose_store_icon(1024, STORE_DIR / "apple-app-store" / "icon-1024x1024.png")
        print("Generated store icons (512x512 Play, 1024x1024 Apple RGB)")

    fg_tasks: list[tuple[dict[str, str], Path, Path]] = []
    slide_tasks: list[dict[str, Any]] = []

    for locale in langs:
        loc_copy = copy_data["locales"][locale]
        qr_raw = RAW_DIR / locale / "phone" / "02-qr-dark.png"
        if qr_raw.is_file():
            fg_out = STORE_DIR / "google-play" / locale / "feature-graphic-1024x500.png"
            fg_tasks.append((loc_copy["featureGraphic"], qr_raw, fg_out))

        if feature_graphic_only:
            continue

        for (
            store_dir,
            raw_target,
            out_folder,
            canvas_size,
            is_tablet,
            top_pad,
            bot_pad,
            has_island,
        ) in SCREENSHOT_SPECS:
            if raw_target not in targets:
                continue
            for slide_id in SLIDE_IDS:
                raw_path = RAW_DIR / locale / raw_target / f"{slide_id}.png"
                if not raw_path.is_file():
                    raise FileNotFoundError(f"Missing raw capture: {raw_path}")
                out_path = STORE_DIR / store_dir / locale / out_folder / f"{slide_id}.png"
                slide_tasks.append(
                    {
                        "raw_path": raw_path,
                        "out_path": out_path,
                        "canvas_size": canvas_size,
                        "slide_id": slide_id,
                        "copy_entry": loc_copy["slides"][slide_id],
                        "is_tablet": is_tablet,
                        "top_pad_logical": top_pad,
                        "bottom_pad_logical": bot_pad,
                        "has_island": has_island,
                    }
                )

    max_workers = jobs if jobs and jobs > 0 else max(1, min(8, os.cpu_count() or 4))
    if max_workers == 1:
        for task in fg_tasks:
            rel = _feature_graphic_worker(task)
            print(f"Generated feature graphic: {rel}")
        for task in slide_tasks:
            _slide_worker(task)
    else:
        with ProcessPoolExecutor(max_workers=max_workers) as pool:
            for rel in pool.map(_feature_graphic_worker, fg_tasks):
                print(f"Generated feature graphic: {rel}")
            list(pool.map(_slide_worker, slide_tasks))

    if slide_tasks:
        print(
            f"Generated {len(slide_tasks)} framed screenshots across {len(langs)} locale(s) "
            f"(workers: {max_workers})"
        )

    if sync_web and "en-US" in langs and "phone" in targets:
        sync_web_assets(feature_graphic_only=feature_graphic_only)


def verify_all(langs: list[str], targets: list[str], *, sync_web: bool = True) -> list[str]:
    errors: list[str] = []

    def check_image(path: Path, expected_size: tuple[int, int], max_bytes: int) -> None:
        if not path.is_file():
            errors.append(f"Missing asset: {path}")
            return
        file_bytes = path.stat().st_size
        if file_bytes == 0:
            errors.append(f"Empty file: {path}")
            return
        if file_bytes > max_bytes:
            errors.append(f"File too large ({file_bytes} > {max_bytes}): {path}")
        with Image.open(path) as im:
            if im.size != expected_size:
                errors.append(
                    f"Size mismatch for {path}: got {im.size}, expected {expected_size}"
                )
            if im.mode != "RGB":
                errors.append(f"Non-RGB mode (alpha present?) for {path}: {im.mode}")
            stat = ImageStat.Stat(im)
            if sum(stat.stddev) < 10.0:
                errors.append(f"Suspiciously uniform/blank image: {path}")

    check_image(STORE_DIR / "google-play" / "icon-512x512.png", (512, 512), 1024 * 1024)
    check_image(
        STORE_DIR / "apple-app-store" / "icon-1024x1024.png",
        (1024, 1024),
        10 * 1024 * 1024,
    )

    for locale in langs:
        if "phone" in targets:
            check_image(
                STORE_DIR / "google-play" / locale / "feature-graphic-1024x500.png",
                (1024, 500),
                15 * 1024 * 1024,
            )
        for store_dir, raw_target, out_folder, canvas_size, _, _, _, _ in SCREENSHOT_SPECS:
            if raw_target not in targets:
                continue
            for slide_id in SLIDE_IDS:
                check_image(
                    STORE_DIR / store_dir / locale / out_folder / f"{slide_id}.png",
                    canvas_size,
                    8 * 1024 * 1024,
                )

    if sync_web and "en-US" in langs and "phone" in targets:
        check_image(LEGACY_WEB_DIR / "Banner.jpg", (1024, 500), 5 * 1024 * 1024)
        for jpg_name in WEB_SLIDE_MAP:
            check_image(LEGACY_WEB_DIR / jpg_name, (824, 1784), 5 * 1024 * 1024)

    return errors


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Build & verify Contact Quick Share store and website assets."
    )
    parser.add_argument(
        "--langs",
        nargs="+",
        default=list(LOCALES),
        help="Store locales (e.g. en-US fr-FR es-ES pt-BR de-DE it-IT nl-NL pl-PL)",
    )
    parser.add_argument(
        "--targets",
        nargs="+",
        default=["phone", "tablet7", "tablet10", "ipad"],
        help="Target raw IDs",
    )
    parser.add_argument(
        "--verify",
        action="store_true",
        help="Verify all generated files after building",
    )
    parser.add_argument(
        "--verify-only",
        action="store_true",
        help="Only verify existing generated files",
    )
    parser.add_argument(
        "--feature-graphic-only",
        action="store_true",
        help="Rebuild only the Google Play Feature Graphics (and Banner.jpg)",
    )
    parser.add_argument(
        "--no-sync-web",
        action="store_true",
        help="Do not update design/google-play/Banner.jpg and Screen *.jpg",
    )
    parser.add_argument(
        "--jobs",
        type=int,
        default=None,
        help="Parallel worker processes (default: up to 8 CPU cores)",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    copy_data = json.loads(COPY_JSON.read_text(encoding="utf-8"))
    sync_web = not args.no_sync_web

    if not args.verify_only:
        build_all(
            copy_data,
            args.langs,
            args.targets,
            feature_graphic_only=args.feature_graphic_only,
            sync_web=sync_web,
            jobs=args.jobs,
        )

    if args.verify or args.verify_only:
        errors = verify_all(args.langs, args.targets, sync_web=sync_web)
        if errors:
            for err in errors:
                print(f"ERROR: {err}", file=sys.stderr)
            return 1
        print(
            "Verification OK: all icons, feature graphics, screenshots, and synced web assets match exact dimensions, RGB (no alpha), and size limits."
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
