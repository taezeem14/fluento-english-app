"""Ensure bundled offline SIL OFL fonts, original CC0 WAV SFX, and BLUE launcher icons exist."""

from __future__ import annotations

import math
import struct
import wave
import zlib
from pathlib import Path
from urllib.request import urlopen

ROOT = Path(__file__).resolve().parents[1]

FONT_SOURCES = {
    ROOT / "assets" / "fonts" / "Nunito-Variable.ttf": (
        "https://github.com/google/fonts/raw/main/ofl/nunito/Nunito%5Bwght%5D.ttf"
    ),
    ROOT / "assets" / "fonts" / "NotoNastaliqUrdu-Variable.ttf": (
        "https://github.com/google/fonts/raw/main/ofl/notonastaliqurdu/NotoNastaliqUrdu%5Bwght%5D.ttf"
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


def _render_bolt_icon_png(size: int) -> bytes:
    """Render an original BLUE Bolt mascot launcher icon as an RGBA PNG."""
    rows: list[bytes] = []
    cx = (size - 1) / 2.0
    cy = (size - 1) / 2.0
    r_outer = size * 0.46
    r_core = size * 0.13
    for y in range(size):
        row = bytearray([0])
        ny = (y - cy) / (size / 2.0)
        for x in range(size):
            nx = (x - cx) / (size / 2.0)
            dist = math.hypot(x - cx, y - cy)
            # Rounded square background (#1CB0F6 -> #1899D6)
            box = max(abs(nx), abs(ny))
            if box > 0.96:
                row.extend((0, 0, 0, 0))
                continue
            r, g, b, a = (28, 176, 246, 255) if y < cy else (24, 153, 214, 255)
            # Bolt circular head silhouette
            if dist < r_outer * 0.78:
                r, g, b = 132, 216, 255  # #84D8FF body highlight
                if dist < r_outer * 0.68:
                    r, g, b = 28, 176, 246
            # Expressive eyes
            eye_l = math.hypot(nx + 0.22, ny + 0.08)
            eye_r = math.hypot(nx - 0.22, ny + 0.08)
            if eye_l < 0.13 or eye_r < 0.13:
                r, g, b = 255, 255, 255
                if eye_l < 0.06 or eye_r < 0.06:
                    r, g, b = 19, 31, 36
            # Glowing cyan arc-reactor chest core
            core_d = math.hypot(x - cx, y - (cy + size * 0.2))
            if core_d < r_core:
                r, g, b = 224, 247, 255
            row.extend((r, g, b, a))
        rows.append(bytes(row))
    raw = zlib.compress(b"".join(rows), level=6)
    ihdr = struct.pack("!IIBBBBB", size, size, 8, 6, 0, 0, 0)
    return (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", ihdr)
        + _png_chunk(b"IDAT", raw)
        + _png_chunk(b"IEND", b"")
    )


def ensure_launcher_icons() -> None:
    targets: list[tuple[Path, int]] = [
        (ROOT / "android/app/src/main/res/mipmap-mdpi/ic_launcher.png", 48),
        (ROOT / "android/app/src/main/res/mipmap-hdpi/ic_launcher.png", 72),
        (ROOT / "android/app/src/main/res/mipmap-xhdpi/ic_launcher.png", 96),
        (ROOT / "android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png", 144),
        (ROOT / "android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png", 192),
        (ROOT / "web/favicon.png", 32),
        (ROOT / "web/icons/Icon-192.png", 192),
        (ROOT / "web/icons/Icon-512.png", 512),
        (ROOT / "web/icons/Icon-maskable-192.png", 192),
        (ROOT / "web/icons/Icon-maskable-512.png", 512),
    ]
    for path, px in targets:
        if not path.exists():
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(_render_bolt_icon_png(px))


if __name__ == "__main__":
    ensure_sfx()
    ensure_fonts()
    ensure_launcher_icons()
    print("Fluento offline fonts, original SFX, and launcher icons verified.")
