# Benchmark: sequential vs parallel CHIRPS clipping

Part of the [project README](../../README.md) documentation.

**Date:** 16 December 2026
**Machine:** 14-core, 16 GB RAM laptop; Ubuntu 24.04 on WSL2; project on the Windows NTFS filesystem
**Software:** R 4.6.2, terra 1.9.50, future.apply with `future::multisession`
**Task:** crop the 132 raw CHIRPS monthly GeoTIFFs (2015–2025) to the study-area bounding box and write LZW-compressed outputs to a scratch directory
**Method:** 3 runs per configuration; median reported. Output files were deleted between runs.

| Workers | Median (s) | Min (s) | Max (s) | Speedup vs sequential |
|---|---|---|---|---|
| 1 (sequential `lapply`) | 5.33 | 5.26 | 5.72 | 1.00 |
| 2 | 5.57 | 5.43 | 5.63 | 0.96 |
| 4 | 4.87 | 4.64 | 4.92 | 1.09 |
| 8 | 8.43 | 6.38 | 9.25 | 0.63 |

![Benchmark plot](clip_benchmark.png)

Raw data: `clip_benchmark_runs.csv`. Summary: `clip_benchmark_summary.csv`.

## Interpretation

- Parallel execution gave no reliable gain. The best result (4 workers) was 9%
  faster, which is within run-to-run variation. Eight workers was markedly
  slower.
- Each crop takes about 40 ms, so the work per file is small relative to the
  overhead of starting workers and passing results back.
- The slowdown at 8 workers is consistent with contention on the WSL2 to NTFS
  file bridge, but this was not tested directly.
- `parallel::mclapply()` cannot be used inside Positron because it forks the
  R session. `future::multisession` works, but only after passing plain
  numeric bounding boxes rather than `terra` objects.
- Sequential execution remains the default. Parallel execution should be
  reconsidered only if the per-file work becomes much heavier, for example
  larger rasters or regional extents.

## Limits of this benchmark

- One task, one machine, three runs per configuration.
- Files were read from the Windows page cache after the first sequential run,
  so cold-cache behaviour was not measured.
- The result does not show that parallelism is useless in general. It shows
  that it does not help for this task on this setup.
