"""Tests for Fluento content pack schema validation."""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from validate_packs import validate_all_packs


def test_all_bundled_packs_are_valid() -> None:
    """Every bundled pack under assets/content/packs must pass schema checks."""
    errors = validate_all_packs()
    assert errors == [], f"Schema validation errors: {errors}"
