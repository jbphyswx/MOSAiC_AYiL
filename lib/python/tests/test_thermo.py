"""Offline thermodynamic derivatives."""

from __future__ import annotations

from pathlib import Path

import pytest

from mosaic_ayil.thermo import read_prof_inp_zf


def test_read_prof_inp(synthetic_run_dir: Path) -> None:
    # the `#` header is skipped and column 1 is read
    zf = read_prof_inp_zf(synthetic_run_dir / "prof.inp.001", n_levels=4)
    assert zf[0] == pytest.approx(25.0)
