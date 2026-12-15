"""Fielddump merge."""

from __future__ import annotations

from pathlib import Path

from mosaic_ayil.fielddump import merge_fielddump


def test_scalar_renamed(synthetic_run_dir: Path) -> None:
    ds = merge_fielddump(synthetic_run_dir, include_staggered=False)
    assert "n_rain" in ds
