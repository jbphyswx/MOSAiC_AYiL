"""Zarr round trip."""

from __future__ import annotations

from pathlib import Path

import numpy as np
import xarray as xr

from mosaic_ayil.fielddump import merge_fielddump
from mosaic_ayil.zarr_store import write_dataset_zarr


def test_zarr_roundtrip(synthetic_run_dir: Path, tmp_path: Path) -> None:
    ds = merge_fielddump(synthetic_run_dir, include_staggered=False)
    out = tmp_path / "data.zarr"
    write_dataset_zarr(ds, out)
    # Blosc is lossless
    np.testing.assert_array_equal(xr.open_zarr(out)["qt"].values, ds["qt"].values)
