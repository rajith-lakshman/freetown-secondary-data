# Input data audit: derived study box

Part of the [project README](../README.md) documentation.

**Generated:** 16 December 2026
**Study area:** Western Urban (SLE)
**Derived bbox:** xmin -13.298, ymin 8.396, xmax -13.185, ymax 8.5 (WGS84, from the district boundary)

Scripts 02 to 08 were rerun on this extent; earlier clipped files for a hand-set box were moved to `data_processed/handset_backup/`.

## 1. Administrative boundaries (GADM)

| level| features| empty_geom| invalid_geom| crs_epsg|
|-----:|--------:|----------:|------------:|--------:|
|     0|        1|          0|            0|     4326|
|     1|        4|          0|            0|     4326|
|     2|       14|          0|            0|     4326|
|     3|      153|          0|            0|     4326|

Study-area district (`freetown_district.gpkg`): 1 feature; its bounding box defines the derived bbox.

## 2. CHIRPS monthly rainfall

- Raw national (Africa) files: 132 found; expected 132 (2015-2025). Missing: none.
- Raw files: 2400000 cells each. Sentinel (-9999) cells per file: 1162393 to 1162393 (48.4%). These are ocean and outside-coverage cells. The nodata flag is not set in these files, so -9999 must be masked explicitly before any raster statistic.

- Clipped files (`*_freetown.tif`): 132 found.
- Clipped extent (cell-snapped): -13.3, -13.2, 8.4, 8.5.
- Clipped cells per file: 4; sentinel cells per file: 0 to 0.

- CHIRPS cells whose centres fall inside the derived bbox: 4 (of 4 in the clipped grid). The derived box is about 0.11 by 0.10 degrees, so it is represented by only a few 0.05 degree cells; the rainfall time series is a single-cell value.

- Centre-point series (`chirps_monthly_freetown_point.csv`): 132 months; NA: 0; sentinel values: 0; range 3.1 to 1373.5 mm.
- Annual summary: 10 complete hydrological years (2015 to 2024). The incomplete final year is excluded.

## 3. Flood events

- DFO global archive: 5503 events; 67 invalid geometries; begin dates 1985-01-01 to 2024-01-06.
- DFO events for SLE: 7. Missing values:

|column           | pct_missing|
|:----------------|-----------:|
|subdivision_name |       100.0|
|glide_number     |        71.4|
|report_number    |         0.0|
|country          |         0.0|
|area_km2         |         0.0|

- Event centroids inside the derived bbox: 0 of 7. Footprints are national-scale (460 to 26999 km2), so they are not local extents.
- Zero recorded for deaths in 2 events and for displaced in 2 events; zeros may mean not reported.
- EM-DAT: not downloaded (manual step); pipeline uses DFO only.

## 4. Rasters

|file                        |  cells| pct_NA| n_sentinel_m9999| n_negative_other|    min|    max|extent                         |
|:---------------------------|------:|------:|----------------:|----------------:|------:|------:|:------------------------------|
|srtm_freetown_z10.tif       |  25232|   0.00|                0|             2866| -40.00| 772.00|-13.298, -13.185, 8.395, 8.5   |
|gsw_occurrence_freetown.tif | 188825|   0.00|                0|                0|   0.00| 100.00|-13.299, -13.185, 8.396, 8.499 |
|worldpop_freetown_2020.tif  |  17125|  20.47|                0|                0|   0.21| 230.52|-13.299, -13.185, 8.395, 8.5   |
|flood_prone_mask.tif        |  25232|   0.00|                0|                0|   0.00|   1.00|-13.298, -13.185, 8.395, 8.5   |

- SRTM cells below 0 m (sea or below-sea-level): 2866 of 25232. Flood-prone mask cells that are below 0 m: 12 of 2522 flagged cells.
- WorldPop 2020 total within the derived extent: 1,035,376 (NA cells excluded). Raw national file has 36.6% NA cells.

- JRC GSW raw tile (1.6e+09 cells): range 0 to 255. Value 255 is nodata in this product; the derived clip should be checked for it.

## 5. Health facilities

- Health facilities nationally: 574; inside the derived bbox: 82.

|column           | pct_missing|
|:----------------|-----------:|
|capacity_persons |       100.0|
|addr_full        |       100.0|
|name_en          |        97.9|
|operator_type    |        97.9|

