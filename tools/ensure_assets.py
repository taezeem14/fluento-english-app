"""Ensure bundled offline SIL OFL fonts and original CC0 WAV SFX exist."""

from __future__ import annotations

import math
import struct
import wave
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


if __name__ == "__main__":
    ensure_sfx()
    ensure_fonts()
    print("Fluento offline fonts and original SFX verified.")
