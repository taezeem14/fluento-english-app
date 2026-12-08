"""Ensure bundled offline SIL OFL fonts, original CC0 WAV SFX, and BLUE Bolt launcher icons exist."""

from __future__ import annotations

import math
import struct
import wave
import zlib
from pathlib import Path
from urllib.request import urlopen

ROOT = Path(__file__).resolve().parents[1]

FONT_SOURCES = {
    ROOT / "assets" / "fonts" / "Fredoka-Medium.ttf": (
        "https://fonts.gstatic.com/s/fredoka/v17/X7nP4b87HvSqjb_WIi2yDCRwoQ_k7367_B-i2yQag0-mac3OwyLMFg.ttf"
    ),
    ROOT / "assets" / "fonts" / "Fredoka-SemiBold.ttf": (
        "https://fonts.gstatic.com/s/fredoka/v17/X7nP4b87HvSqjb_WIi2yDCRwoQ_k7367_B-i2yQag0-mac3OLyXMFg.ttf"
    ),
    ROOT / "assets" / "fonts" / "Fredoka-Bold.ttf": (
        "https://fonts.gstatic.com/s/fredoka/v17/X7nP4b87HvSqjb_WIi2yDCRwoQ_k7367_B-i2yQag0-mac3OFiXMFg.ttf"
    ),
    ROOT / "assets" / "fonts" / "Nunito-Regular.ttf": (
        "https://fonts.gstatic.com/s/nunito/v32/XRXI3I6Li01BKofiOc5wtlZ2di8HDLshRTM.ttf"
    ),
    ROOT / "assets" / "fonts" / "Nunito-SemiBold.ttf": (
        "https://fonts.gstatic.com/s/nunito/v32/XRXI3I6Li01BKofiOc5wtlZ2di8HDGUmRTM.ttf"
    ),
    ROOT / "assets" / "fonts" / "Nunito-Bold.ttf": (
        "https://fonts.gstatic.com/s/nunito/v32/XRXI3I6Li01BKofiOc5wtlZ2di8HDFwmRTM.ttf"
    ),
    ROOT / "assets" / "fonts" / "Nunito-ExtraBold.ttf": (
        "https://fonts.gstatic.com/s/nunito/v32/XRXI3I6Li01BKofiOc5wtlZ2di8HDDsmRTM.ttf"
    ),
    ROOT / "assets" / "fonts" / "NotoNastaliqUrdu-Variable.ttf": (
        "https://github.com/google/fonts/raw/main/ofl/notonastaliqurdu/NotoNastaliqUrdu%5Bwght%5D.ttf"
    ),
    ROOT / "assets" / "fonts" / "NotoSansArabic-Regular.ttf": (
        "https://fonts.gstatic.com/s/notosansarabic/v33/nwpxtLGrOAZMl5nJ_wfgRg3DrWFZWsnVBJ_sS6tlqHHFlhQ5l3sQWIHPqzCfyGyvuw.ttf"
    ),
    ROOT / "assets" / "fonts" / "NotoSansArabic-Bold.ttf": (
        "https://fonts.gstatic.com/s/notosansarabic/v33/nwpxtLGrOAZMl5nJ_wfgRg3DrWFZWsnVBJ_sS6tlqHHFlhQ5l3sQWIHPqzCfL2uvuw.ttf"
    ),
    ROOT / "assets" / "fonts" / "NotoSansDevanagari-Regular.ttf": (
        "https://fonts.gstatic.com/s/notosansdevanagari/v33/TuGoUUFzXI5FBtUq5a8bjKYTZjtRU6Sgv3NaV_SNmI0b8QQCQmHn6B2OHjbL_08AlXQly-A.ttf"
    ),
    ROOT / "assets" / "fonts" / "NotoSansDevanagari-Bold.ttf": (
        "https://fonts.gstatic.com/s/notosansdevanagari/v33/TuGoUUFzXI5FBtUq5a8bjKYTZjtRU6Sgv3NaV_SNmI0b8QQCQmHn6B2OHjbL_08AlZMiy-A.ttf"
    ),
    ROOT / "assets" / "fonts" / "NotoSansBengali-Regular.ttf": (
        "https://fonts.gstatic.com/s/notosansbengali/v33/Cn-SJsCGWQxOjaGwMQ6fIiMywrNJIky6nvd8BjzVMvJx2mcSPVFpVEqE-6KmsolLudA.ttf"
    ),
    ROOT / "assets" / "fonts" / "NotoSansBengali-Bold.ttf": (
        "https://fonts.gstatic.com/s/notosansbengali/v33/Cn-SJsCGWQxOjaGwMQ6fIiMywrNJIky6nvd8BjzVMvJx2mcSPVFpVEqE-6Kmsm5MudA.ttf"
    ),
}


def _write_wav(path: Path, notes: list[tuple[float, float, float]], sr: int = 22050) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    samples: list[float] = []
    for freq, dur, amp in notes:
        count = int(sr * dur)
        for i in range(count):
            t = i / sr
            env = math.exp(-5.0 * t / dur) * min(1.0, i / 120.0)
            val = amp * env * (
                math.sin(2 * math.pi * freq * t) + 0.25 * math.sin(4 * math.pi * freq * t)
            )
            samples.append(max(-1.0, min(1.0, val)))
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(
            struct.pack("<" + "h" * len(samples), *[int(s * 32767) for s in samples])
        )


def ensure_sfx() -> None:
    sfx_dir = ROOT / "assets" / "audio" / "sfx"
    specs: dict[str, list[tuple[float, float, float]]] = {
        "tap.wav": [(520.0, 0.045, 0.35)],
        "correct.wav": [(523.25, 0.11, 0.45), (659.25, 0.11, 0.45), (783.99, 0.22, 0.5)],
        "wrong.wav": [(311.13, 0.14, 0.45), (233.08, 0.24, 0.45)],
        "celebrate.wav": [
            (523.25, 0.1, 0.45),
            (659.25, 0.1, 0.45),
            (783.99, 0.1, 0.45),
            (1046.5, 0.35, 0.55),
        ],
        "level_up.wav": [
            (440.0, 0.09, 0.4),
            (554.37, 0.09, 0.45),
            (659.25, 0.09, 0.45),
            (880.0, 0.3, 0.55),
        ],
    }
    for name, notes in specs.items():
        target = sfx_dir / name
        if not target.exists():
            _write_wav(target, notes)


def ensure_fonts() -> None:
    for dest, url in FONT_SOURCES.items():
        if dest.exists() and dest.stat().st_size > 10_000:
            continue
        dest.parent.mkdir(parents=True, exist_ok=True)
        with urlopen(url, timeout=30) as resp:  # noqa: S310
            dest.write_bytes(resp.read())


def _png_chunk(tag: bytes, data: bytes) -> bytes:
    crc = zlib.crc32(tag + data) & 0xFFFFFFFF
    return struct.pack("!I", len(data)) + tag + data + struct.pack("!I", crc)


def _rounded_rect_sdf(px: float, py: float, cx: float, cy: float, hx: float, hy: float, r: float) -> float:
    dx = max(abs(px - cx) - (hx - r), 0.0)
    dy = max(abs(py - cy) - (hy - r), 0.0)
    return math.hypot(dx, dy) - r


def _point_in_poly(px: float, py: float, poly: list[tuple[float, float]]) -> bool:
    inside = False
    n = len(poly)
    j = n - 1
    for i in range(n):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if ((yi > py) != (yj > py)) and (px < (xj - xi) * (py - yi) / ((yj - yi) or 1e-9) + xi):
            inside = not inside
        j = i
    return inside


def _blend(
    base: tuple[int, int, int, int],
    over: tuple[int, int, int, int],
    alpha: float,
) -> tuple[int, int, int, int]:
    if alpha <= 0.0:
        return base
    if alpha >= 1.0:
        return over
    inv = 1.0 - alpha
    return (
        int(base[0] * inv + over[0] * alpha),
        int(base[1] * inv + over[1] * alpha),
        int(base[2] * inv + over[2] * alpha),
        max(base[3], int(alpha * 255)),
    )


def _sample_bolt_icon(nx: float, ny: float, *, include_background: bool) -> tuple[int, int, int, int]:
    """Sample Bolt launcher icon at normalized coordinates [-1.0, 1.0]."""
    if include_background:
        tile_d = _rounded_rect_sdf(nx, ny, 0.0, 0.0, 0.94, 0.94, 0.42)
        if tile_d > 0.02:
            return (0, 0, 0, 0)
        t = (nx + ny + 2.0) / 4.0
        r = int(51 * (1 - t) + 20 * t)
        g = int(195 * (1 - t) + 128 * t)
        b = int(255 * (1 - t) + 196 * t)
        pixel = (r, g, b, 255)
        gloss = max(0.0, min(0.14, (0.25 - ny) * 0.12))
        if gloss > 0.0:
            pixel = _blend(pixel, (255, 255, 255, 255), gloss)
    else:
        pixel = (0, 0, 0, 0)
        # Keep the adaptive foreground mascot inside Android's 66% safe zone.
        nx = nx / 0.72
        ny = ny / 0.72

    # Antenna stem & glowing golden spark tip
    if abs(nx) <= 0.032 and -0.74 <= ny <= -0.45:
        pixel = _blend(pixel, (224, 247, 255, 255), 1.0)
    tip_d = math.hypot(nx, ny + 0.75)
    if tip_d <= 0.092:
        pixel = _blend(pixel, (255, 244, 191, 255), 1.0)
        if tip_d <= 0.068:
            pixel = _blend(pixel, (255, 200, 0, 255), 1.0)

    # Side headphones / ear-pods
    ear_l = _rounded_rect_sdf(nx, ny, -0.58, -0.02, 0.10, 0.21, 0.09)
    ear_r = _rounded_rect_sdf(nx, ny, 0.58, -0.02, 0.10, 0.21, 0.09)
    if ear_l <= 0.02 or ear_r <= 0.02:
        pixel = _blend(pixel, (132, 216, 255, 255), 1.0)
        if ear_l <= -0.02 or ear_r <= -0.02:
            pixel = _blend(pixel, (15, 108, 171, 255), 1.0)

    # Bolt rounded dome head/torso
    body_d = _rounded_rect_sdf(nx, ny, 0.0, 0.02, 0.56, 0.54, 0.48)
    if body_d <= 0.02:
        bt = max(0.0, min(1.0, (ny + 0.52) / 1.08))
        br = int(132 * (1 - bt) + 24 * bt)
        bg = int(216 * (1 - bt) + 153 * bt)
        bb = int(255 * (1 - bt) + 214 * bt)
        body_col = (br, bg, bb, 255)
        if body_d > -0.025:
            body_col = _blend(body_col, (255, 255, 255, 255), 0.45)
        pixel = body_col

    # Cyber visor
    visor_d = _rounded_rect_sdf(nx, ny, 0.0, -0.12, 0.42, 0.21, 0.20)
    if visor_d <= 0.015:
        visor_col = (19, 31, 36, 255)
        if visor_d > -0.018:
            visor_col = (132, 216, 255, 255)
        pixel = visor_col

    # Expressive eyes + glossy highlights
    for ex in (-0.175, 0.175):
        eye_d = math.hypot(nx - ex, ny + 0.12)
        if eye_d <= 0.112:
            pixel = (255, 255, 255, 255)
            pupil_d = math.hypot(nx - (ex + 0.015), ny + 0.125)
            if pupil_d <= 0.056:
                pixel = (19, 31, 36, 255)
            glint_d = math.hypot(nx - (ex + 0.038), ny + 0.155)
            if glint_d <= 0.024:
                pixel = (255, 255, 255, 255)

    # Golden smile / beak
    beak_poly = [(-0.095, 0.13), (0.095, 0.13), (0.0, 0.21)]
    if _point_in_poly(nx, ny, beak_poly):
        pixel = (255, 200, 0, 255)

    # Chest arc-reactor core + lightning bolt
    core_d = math.hypot(nx, ny - 0.36)
    if core_d <= 0.125:
        pixel = (132, 216, 255, 255)
        if core_d <= 0.105:
            pixel = (15, 28, 34, 255)
        bolt_poly = [
            (0.018, 0.28),
            (-0.055, 0.37),
            (-0.005, 0.37),
            (-0.025, 0.44),
            (0.055, 0.35),
            (0.005, 0.35),
        ]
        if _point_in_poly(nx, ny, bolt_poly):
            pixel = (255, 200, 0, 255)

    if include_background:
        tile_edge = _rounded_rect_sdf(nx, ny, 0.0, 0.0, 0.94, 0.94, 0.42)
        if tile_edge > 0.0:
            cov = max(0.0, min(1.0, 1.0 - tile_edge / 0.02))
            pixel = (pixel[0], pixel[1], pixel[2], int(pixel[3] * cov))
    return pixel


def _render_bolt_icon_png(size: int, *, include_background: bool = True) -> bytes:
    """Render a 2x2 supersampled anti-aliased BLUE Bolt mascot PNG."""
    rows: list[bytes] = []
    scale = 2.0 / max(1, size)
    for y in range(size):
        row = bytearray([0])
        for x in range(size):
            acc_r = acc_g = acc_b = acc_a = 0
            for sy in (0.25, 0.75):
                ny = (y + sy) * scale - 1.0
                for sx in (0.25, 0.75):
                    nx = (x + sx) * scale - 1.0
                    sr, sg, sb, sa = _sample_bolt_icon(
                        nx,
                        ny,
                        include_background=include_background,
                    )
                    acc_r += sr
                    acc_g += sg
                    acc_b += sb
                    acc_a += sa
            row.extend((acc_r >> 2, acc_g >> 2, acc_b >> 2, acc_a >> 2))
        rows.append(bytes(row))
    raw = zlib.compress(b"".join(rows), level=6)
    ihdr = struct.pack("!IIBBBBB", size, size, 8, 6, 0, 0, 0)
    return (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", ihdr)
        + _png_chunk(b"IDAT", raw)
        + _png_chunk(b"IEND", b"")
    )


def ensure_launcher_icons(*, force: bool = False) -> None:
    targets: list[tuple[Path, int, bool]] = [
        (ROOT / "android/app/src/main/res/mipmap-mdpi/ic_launcher.png", 48, True),
        (ROOT / "android/app/src/main/res/mipmap-hdpi/ic_launcher.png", 72, True),
        (ROOT / "android/app/src/main/res/mipmap-xhdpi/ic_launcher.png", 96, True),
        (ROOT / "android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png", 144, True),
        (ROOT / "android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png", 192, True),
        (ROOT / "android/app/src/main/res/drawable/ic_launcher_foreground.png", 216, False),
        (ROOT / "web/favicon.png", 32, True),
        (ROOT / "web/icons/Icon-192.png", 192, True),
        (ROOT / "web/icons/Icon-512.png", 512, True),
        (ROOT / "web/icons/Icon-maskable-192.png", 192, True),
        (ROOT / "web/icons/Icon-maskable-512.png", 512, True),
    ]
    rendered_cache: dict[tuple[int, bool], bytes] = {}
    for path, px, with_bg in targets:
        if force or not path.exists():
            key = (px, with_bg)
            if key not in rendered_cache:
                rendered_cache[key] = _render_bolt_icon_png(
                    px,
                    include_background=with_bg,
                )
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(rendered_cache[key])


if __name__ == "__main__":
    ensure_sfx()
    ensure_fonts()
    ensure_launcher_icons()
    print("Fluento offline fonts, original SFX, and BLUE Bolt launcher icons verified.")
