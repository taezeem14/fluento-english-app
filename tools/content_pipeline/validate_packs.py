"""Validate Fluento content packs against JSON Schema definitions."""

from __future__ import annotations

import json
import sys
from pathlib import Path

from jsonschema import Draft202012Validator

ROOT = Path(__file__).resolve().parents[2]
PACKS_DIR = ROOT / "assets" / "content" / "packs"
PIPELINE_DIR = Path(__file__).resolve().parent


def load_json(path: Path) -> object:
    with path.open("r", encoding="utf-8") as fh:
        return json.load(fh)


def validate_all_packs() -> list[str]:
    """Validate all manifests and lessons found under assets/content/packs."""
    errors: list[str] = []
    manifest_schema = load_json(PIPELINE_DIR / "schema_manifest.json")
    manifest_validator = Draft202012Validator(manifest_schema)

    lesson_schema_path = PIPELINE_DIR / "schema_lesson.json"
    lesson_validator = (
        Draft202012Validator(load_json(lesson_schema_path))
        if lesson_schema_path.exists()
        else None
    )

    if not PACKS_DIR.exists():
        return errors

    manifests = sorted(PACKS_DIR.glob("*/manifest.json"))
    for manifest_path in manifests:
        data = load_json(manifest_path)
        for err in manifest_validator.iter_errors(data):
            errors.append(f"{manifest_path}: {err.message}")

        if lesson_validator is not None:
            lessons_dir = manifest_path.parent / "lessons"
            for lesson_path in sorted(lessons_dir.glob("*.json")):
                lesson_data = load_json(lesson_path)
                for err in lesson_validator.iter_errors(lesson_data):
                    errors.append(f"{lesson_path}: {err.message}")

    return errors


def main() -> int:
    errors = validate_all_packs()
    if errors:
        for error in errors:
            print(f"ERROR: {error}", file=sys.stderr)
        return 1
    print("Content pack validation passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
