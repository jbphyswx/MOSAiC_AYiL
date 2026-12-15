"""Batch convert discovery."""

from __future__ import annotations

from pathlib import Path

from mosaic_ayil.convert_batch import convert_runs_batch, discover_run_dirs


def test_discover_run_dirs(synthetic_run_dir: Path) -> None:
    # only date-named directories that hold tiles
    runs = synthetic_run_dir.parent
    (runs / "20200101").mkdir(parents=True, exist_ok=True)
    assert [p.name for p in discover_run_dirs(runs)] == ["20990101"]


def test_batch_skips_empty_time_fielddump(tmp_path: Path) -> None:
    from conftest import _write_tile

    run = tmp_path / "runs" / "20200102"
    run.mkdir(parents=True)
    _write_tile(run / "fielddump.000.000.001.nc", ix=0, iy=0, nx=3, ny=3, nz=4, nt=0)
    results = convert_runs_batch([run], add_thermo=False, include_staggered=False, include_fluxes=False)
    assert results["skipped_no_snapshots"] == [str(run.resolve())]
