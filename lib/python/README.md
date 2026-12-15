# AYiL Python post-processing

Merge DALES `fielddump.*.*.001.nc` MPI tiles into a single [Zarr](https://zarr.dev/) store per run day.

**Prerequisite:** tiles must have `time > 0` (see [docs/fielddump_and_chunking.md](../../docs/fielddump_and_chunking.md) and [dales_ayil/MOSAiC_AYIL_FORK.md](../../dales_ayil/MOSAiC_AYIL_FORK.md)).

## Environment (conda-forge)

Uses the **`MOSAiC_AYiL`** conda env:

```bash
conda env update -n MOSAiC_AYiL -f lib/python/environment.yml
```

Dependencies: `xarray`, `zarr`, `netcdf4`, `pytest` (all from conda-forge). Compression uses `zarr.codecs.BloscCodec` (Zarr v3 API), not `numcodecs` in encoding.

## Convert fielddump → Zarr

```bash
./scripts/convert_to_zarr.sh
# all runs/YYYYMMDD with fielddump tiles

./scripts/convert_to_zarr.sh runs/20200720
# -> runs/20200720/data.zarr/
```

**Primary entry point** (paths, progress, and logs are in Python — `convert_to_zarr.sh` only activates conda):

```bash
cd lib/python
conda run -n MOSAiC_AYiL python -m mosaic_ayil.convert
conda run -n MOSAiC_AYiL python -m mosaic_ayil.convert runs/20200720 -v --overwrite
```

- **Default batch:** every `runs/YYYYMMDD` with `fielddump.*.*.001.nc`.
- **Partial days:** converted without `.ayil_complete` (whatever snapshots exist).
- **Skips** days marked `.ayil_running` (still simulating).
- **Skips** `data.zarr` that already matches fielddump; **rewrites** when fielddump gained time steps or newer tiles (full merge, not incremental append along time).
- Batch log: `runs/convert_batch.log`; single-day log: `runs/YYYYMMDD/logs/convert.log`.

Options: `--help` (`--complete-only`, `--no-update`, `--overwrite`, `--no-staggered`, …).

By default the converter adds **`pressure`**, **`exner`** and **`temperature`** `(time, z, y, x)`. If rebuilt `dales4` wrote them in fielddump (`presf`, `exnf`, `tmp0`), those are used, with pressure and exner `(time, z)`; otherwise `mosaic_ayil.thermo` computes pressure and exner `(z)` offline from the first dump time (DALES `diagfld`, then `T = exner * thl + (L_v/c_p) * ql`; needs `scm_in.nc` and `prof.inp.<expnr>`).

Programmatic API: `convert_run(..., consolidated=True)` and `write_dataset_zarr(..., consolidated=True, zarr_format=3, codec=None)` — defaults match the CLI; no module globals to edit.

## Zarr chunking (fixed preset B)

See the root [README.md](../../README.md#simulation-length-and-slurm-chunking) for the **2 h vs 3 h** discrepancy between Zenodo `namoptions` and the JAMES paper.

Predetermined for the AYiL domain (`320×320` horizontal, `200` vertical levels, `1800 s` fielddump cadence, `6` dumps per `10800 s` run):

| Dim | Chunk | Tiles |
|-----|-------|-------|
| time | 6 | full 3 h run per chunk |
| z | 100 | 2 |
| y | 80 | 4 |
| x | 80 | 4 |

~14.6 MiB uncompressed per `(time, z, y, x)` float32 chunk (15_360_000 B, before Blosc). Constants live in `mosaic_ayil/zarr_store.py` as `FIELDDUMP_CHUNKS_*`.

## Tests

```bash
cd lib/python
conda run -n MOSAiC_AYiL pytest
```

Tests use synthetic NetCDF tiles only (no live run required).

## Output layout

Stores are **Zarr v3** with Blosc (zstd, bitshuffle) via `zarr.codecs.BloscCodec`. Writes use **consolidated metadata** (embedded in root `zarr.json` — not part of the v3 spec, but supported by zarr-python/xarray and much faster to open than per-array metadata walks).

| Variable class | Examples | Dimensions |
|----------------|----------|------------|
| Cell-centered | `qt`, `ql`, `thl`, `buoy`, microphysics scalars | `(time, z, y, x)` |
| Thermo | `pressure`, `exner`, `temperature` | fielddump (`tmp0` / `presf`) or offline thermo |
| Vertical flux (w level) | `wqtt`, `wthlt`, `wqlt`, `wtemp`, `wqit`, `wthvt` | `(time, zw, y, x)` — needs **rebuilt** `dales4` |
| Flux at cell center | `*_c` suffix (e.g. `wtemp_c`) | `(time, z, y, x)` — mean of adjacent `zw` fluxes |
| Staggered winds | `u`, `v`, `w` (MPI tiles stitched) | `u`: `(time, z, y, xu)`; `v`: `(time, z, yv, x)`; `w`: `(time, zw, y, x)` |

`wtemp` is total **temperature** flux (`exner * wthlt + (L_v/c_p) * wqlt`, same as DALES `t0h` chain). `wqit` is total **ice mixing ratio** flux (SB3 `q_ice` / `sv008`). `wthvt` is buoyancy (virtual θ) flux. If tiles only have `wqtt`/`wthlt`/`wqlt`, convert derives `wtemp` offline; `wqit` still needs a re-run. Re-run after updating `modfielddump.f90`.

Passive tracers from `sv001`–`sv012` in NetCDF are renamed to SB3 bulk micro names (e.g. `n_rain`, `q_rain`, …) per `mosaic_ayil/scalar_names.py` and `dales_ayil/src/modmicrodata3.f90`.

There are **no** `u_tile_*` / per-rank variables in the store — only global merged fields and a single coordinate set (`time`, `z`, `y`, `x`, plus staggered `xu`, `yv`, `zw` when winds are included).

Re-convert existing days with `--overwrite` after upgrading the merge code.
