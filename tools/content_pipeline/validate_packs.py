"""Validate Fluento content packs against JSON Schema definitions and integrity rules."""

from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path
from typing import Any

from jsonschema import Draft202012Validator

ROOT = Path(__file__).resolve().parents[2]
PACKS_DIR = ROOT / "assets" / "content" / "packs"
PIPELINE_DIR = Path(__file__).resolve().parent

REQUIRED_EXERCISE_TYPES: frozenset[str] = frozenset(
    {
        "multiple_choice",
        "word_bank",
        "translate_to_en",
        "translate_to_native",
        "listening",
        "speaking",
        "match_pairs",
        "fill_blank",
        "tap_hear",
        "flashcard",
        "dialogue",
        "sentence_correction",
    }
)


def load_json(path: Path) -> Any:
    """Load a UTF-8 JSON file."""
    with path.open("r", encoding="utf-8") as fh:
        return json.load(fh)


def compute_pack_hash(pack_dir: Path, lesson_files: list[str]) -> str:
    """Recompute deterministic SHA-256 content hash over all pack data files."""
    hasher = hashlib.sha256()
    ordered_files = [
        pack_dir / "units.json",
        pack_dir / "vocab.json",
        pack_dir / "sentences.json",
        pack_dir / "roleplays.json",
        *[pack_dir / rel for rel in lesson_files],
    ]
    for file_path in ordered_files:
        if file_path.exists():
            hasher.update(file_path.read_bytes())
    return hasher.hexdigest()


def _extract_lessons(lesson_data: Any) -> list[dict[str, Any]]:
    """Support unit-grouped bundles ({unit_id, lessons: [...]}) and standalone lessons."""
    if isinstance(lesson_data, dict) and isinstance(lesson_data.get("lessons"), list):
        return lesson_data["lessons"]
    if isinstance(lesson_data, list):
        return lesson_data
    if isinstance(lesson_data, dict):
        return [lesson_data]
    return []


def validate_pack(pack_dir: Path) -> list[str]:
    """Validate a single content pack directory against schemas & integrity rules."""
    errors: list[str] = []
    manifest_path = pack_dir / "manifest.json"
    if not manifest_path.exists():
        return [f"{pack_dir}: missing manifest.json"]

    manifest_validator = Draft202012Validator(load_json(PIPELINE_DIR / "schema_manifest.json"))
    lesson_validator = Draft202012Validator(load_json(PIPELINE_DIR / "schema_lesson.json"))
    vocab_validator = Draft202012Validator(load_json(PIPELINE_DIR / "schema_vocab.json"))

    manifest = load_json(manifest_path)
    for err in manifest_validator.iter_errors(manifest):
        errors.append(f"{manifest_path}: {err.message}")

    # Validate unit-grouped (or individual) lesson files
    lesson_files: list[str] = list(manifest.get("lesson_files") or [])
    lessons_dir = pack_dir / "lessons"
    discovered = [f"lessons/{p.name}" for p in sorted(lessons_dir.glob("*.json"))] if lessons_dir.exists() else []
    target_lesson_files = lesson_files or discovered

    seen_lesson_ids: set[str] = set()
    seen_exercise_ids: set[str] = set()
    seen_exercise_types: set[str] = set()
    total_lessons = 0

    for rel_path in target_lesson_files:
        full_path = pack_dir / rel_path
        if not full_path.exists():
            errors.append(f"{manifest_path}: listed lesson file missing: {rel_path}")
            continue
        raw_data = load_json(full_path)
        lessons = _extract_lessons(raw_data)
        if not lessons:
            errors.append(f"{full_path}: no lessons found")
            continue
        for idx, lesson in enumerate(lessons):
            total_lessons += 1
            for err in lesson_validator.iter_errors(lesson):
                errors.append(f"{full_path}[{idx}]: {err.message}")
            lid = str(lesson.get("id") or "")
            if lid in seen_lesson_ids:
                errors.append(f"{full_path}: duplicate lesson id '{lid}'")
            seen_lesson_ids.add(lid)
            for ex in lesson.get("exercises") or []:
                eid = str(ex.get("id") or "")
                if eid in seen_exercise_ids:
                    errors.append(f"{full_path}: duplicate exercise id '{eid}'")
                seen_exercise_ids.add(eid)
                etype = str(ex.get("type") or "")
                seen_exercise_types.add(etype)

    missing_types = sorted(REQUIRED_EXERCISE_TYPES - seen_exercise_types)
    if missing_types:
        errors.append(f"{pack_dir}: missing exercise types: {missing_types}")

    # Validate vocab.json
    vocab_path = pack_dir / "vocab.json"
    vocab_count = 0
    if vocab_path.exists():
        vocab_data = load_json(vocab_path)
        vocab_items = vocab_data.get("items", []) if isinstance(vocab_data, dict) else vocab_data
        vocab_count = len(vocab_items)
        seen_vocab_ids: set[str] = set()
        for idx, item in enumerate(vocab_items):
            for err in vocab_validator.iter_errors(item):
                errors.append(f"{vocab_path}[{idx}]: {err.message}")
            vid = str(item.get("id") or "")
            if vid in seen_vocab_ids:
                errors.append(f"{vocab_path}: duplicate vocab id '{vid}'")
            seen_vocab_ids.add(vid)
    else:
        errors.append(f"{pack_dir}: missing vocab.json")

    # Validate sentences.json
    sentences_path = pack_dir / "sentences.json"
    sentence_count = 0
    if sentences_path.exists():
        sent_data = load_json(sentences_path)
        sent_list = sent_data.get("sentences", []) if isinstance(sent_data, dict) else sent_data
        sentence_count = len(sent_list)
        seen_en: set[str] = set()
        for idx, sent in enumerate(sent_list):
            en = str(sent.get("english") or "").strip().casefold()
            if not en:
                errors.append(f"{sentences_path}[{idx}]: empty english sentence")
            elif en in seen_en:
                errors.append(f"{sentences_path}[{idx}]: duplicate sentence '{sent.get('english')}'")
            seen_en.add(en)
    else:
        errors.append(f"{pack_dir}: missing sentences.json")

    # Verify stats match actual counts
    stats = manifest.get("stats") or {}
    if stats.get("lessons") != total_lessons:
        errors.append(f"{manifest_path}: stats.lessons={stats.get('lessons')} != actual {total_lessons}")
    if stats.get("vocab_items") != vocab_count:
        errors.append(f"{manifest_path}: stats.vocab_items={stats.get('vocab_items')} != actual {vocab_count}")
    if stats.get("sentences") != sentence_count:
        errors.append(f"{manifest_path}: stats.sentences={stats.get('sentences')} != actual {sentence_count}")

    # Verify deterministic SHA-256 content hash
    if lesson_files and manifest.get("content_hash"):
        expected_hash = compute_pack_hash(pack_dir, lesson_files)
        if manifest["content_hash"] != expected_hash:
            errors.append(
                f"{manifest_path}: content_hash mismatch "
                f"(manifest={manifest['content_hash'][:12]}, actual={expected_hash[:12]})"
            )

    return errors


def validate_all_packs(packs_dir: Path | None = None) -> list[str]:
    """Validate all packs found under ``assets/content/packs``."""
    target_dir = packs_dir or PACKS_DIR
    errors: list[str] = []
    if not target_dir.exists():
        return errors

    manifests = sorted(target_dir.glob("*/manifest.json"))
    for manifest_path in manifests:
        errors.extend(validate_pack(manifest_path.parent))

    return errors


def main() -> int:
    """CLI entry point."""
    errors = validate_all_packs()
    if errors:
        for error in errors:
            print(f"ERROR: {error}", file=sys.stderr)
        return 1
    print("Content pack validation passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
