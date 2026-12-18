# Linux and R Geospatial Toolkit

A reference for people new to the Linux command line and to R for geographic
analysis. It collects the command-line tools that sit alongside R's spatial
packages (`terra`, `sf`) and shows where each one fits in a workflow. The
examples use the Western Urban district of Sierra Leone, the study area in the
[project README](../README.md), but the commands apply to any location.

---

## Before You Start

Run the commands below in a bash terminal. The Positron terminal opens one on
Linux and macOS. On Windows, run the terminal inside WSL (Ubuntu) so that you
have bash. Commands assume you are in the project folder unless a step says
otherwise. R code runs in the Positron R console, or from the terminal with
`Rscript`.

---

## 1. Navigating and Organising Files

```bash
# Where am I, and what is here?
pwd                                  # print the working directory
ls                                   # list files
ls -lh                               # long format with human-readable sizes
ls -lh data_raw/                     # list a specific folder

# Move between folders
cd freetown-secondary-data/          # change into the project folder
cd ..                                # go up one level
cd ~                                 # go to your home folder

# Create folders
mkdir -p data_raw/{climate,flood,boundaries,elevation,population,health}

# Copy, move and rename
cp file.csv backup/file.csv          # copy a file
mv old_name.csv new_name.csv         # rename (or move)
mv data_raw/file.csv archive/        # move to another folder

# Delete (permanent: there is no Recycle Bin on Linux)
rm file.csv                          # delete a file
rm -r old_folder/                    # delete a folder and everything in it
```

Use `ls` before any `rm -r`. The project's `scripts/00_setup.R` creates the
standard folders, so you rarely need `mkdir` by hand.

---

## 2. Downloading and Decompressing

Scripts 02 to 04 download the data in R, with retries. The shell tools are
useful for manual downloads and for checking a single file.

```bash
# wget: download a file
wget https://data.chc.ucsb.edu/products/CHIRPS-2.0/africa_monthly/tifs/2020/chirps-v2.0.2020.08.tif.gz
wget -c URL_OF_LARGE_FILE            # -c resumes an interrupted download

# curl: a similar alternative
curl -L -O URL_OF_FILE               # -L follows redirects, -O keeps the file name
curl -C - -o file.tif URL_OF_FILE    # -C - resumes

# Decompress
gunzip chirps-v2.0.2020.08.tif.gz            # decompress in place
zcat chirps-v2.0.2020.08.tif.gz > out.tif    # decompress to a new file
gunzip *.gz                                  # decompress every .gz in the folder
```

---

## 3. Inspecting Files Before Loading Them

Check what you have before you load it into R.

```bash
# Sizes and types
ls -lh data_processed/climate/       # sizes of the processed climate files
du -sh data_raw/                     # total size of a folder
file mystery_file                    # identify a file's type

# Text files (CSV and similar)
head -n 5 data_processed/climate/chirps_monthly_freetown_point.csv
tail -n 10 logfile.txt               # last 10 lines
wc -l data_processed/climate/chirps_monthly_freetown_point.csv   # lines (about rows + 1)

# Searching inside files
grep "Sierra Leone" dfo_flood_archive.csv    # lines containing a phrase
grep -i "flood" *.txt                        # -i ignores case; works across files
grep -c "2017" flood_events.csv              # count matching lines

# Column summaries (install with: sudo apt-get install csvkit)
csvstat data_processed/climate/chirps_annual_summary.csv
csvcut -n data_processed/climate/chirps_annual_summary.csv   # list column names

# Rasters (install with: sudo apt-get install gdal-bin)
gdalinfo data_processed/climate/chirps-v2.0.2015.01_freetown.tif
gdalinfo -stats data_processed/flood/gsw_occurrence_freetown.tif
```

Raw CHIRPS files do not set a nodata flag, so the -9999 cells show up as real
values in `gdalinfo -stats` on the raw files. Mask them before computing
statistics. See [docs/data_audit.md](data_audit.md) for the details.

---

## 4. Raster Processing with GDAL

GDAL is the library that reads and writes most spatial formats. `terra` and
`sf` use it internally. Its command-line tools do the same jobs as `terra`
functions, and they are useful for batch processing many files.

```bash
# Install (Ubuntu)
sudo apt-get update
sudo apt-get install gdal-bin python3-gdal

# Reproject (terra::project)
# Freetown lies in UTM zone 28N (EPSG:32628), not 29N.
gdalwarp -t_srs EPSG:32628 input_wgs84.tif output_utm28n.tif

# Clip to a bounding box (terra::crop)
# -projwin takes: upper-left x, upper-left y, lower-right x, lower-right y
gdal_translate -projwin -13.298 8.5 -13.185 8.396 input.tif clipped.tif

# Clip to a polygon (terra::mask)
gdalwarp -cutline district.gpkg -crop_to_cutline national.tif district_clip.tif

# Merge tiles into one raster (terra::mosaic)
gdal_merge.py -o merged.tif tile1.tif tile2.tif tile3.tif

# Compress with LZW (lossless; the project uses this for its rasters)
gdal_translate -co COMPRESS=LZW input.tif output_compressed.tif

# Summary statistics
gdalinfo -stats raster.tif
```

The clip example uses the derived study box from
[docs/data_audit.md](data_audit.md). In the project, the same values come from
`R/derive_params.R`, so check that your numbers match the current
`data_processed/derived_params.rds` before reusing them.

---

## 5. Vector Data with GDAL/OGR

```bash
# Inspect a GeoPackage or shapefile
ogrinfo -al -so data_raw/boundaries/sle_gadm_adm2.gpkg   # -so = summary only
ogrinfo -al data_raw/boundaries/sle_gadm_adm2.gpkg       # all layers and features

# Convert formats (sf::st_write)
ogr2ogr -f GPKG output.gpkg input.geojson
ogr2ogr -f GeoJSON output.geojson input.gpkg
ogr2ogr -f "ESRI Shapefile" output_dir/ input.gpkg

# Filter rows with SQL (run ogrinfo first to find the layer name)
ogr2ogr -f GPKG district.gpkg data_raw/boundaries/sle_gadm_adm2.gpkg \
  -sql "SELECT * FROM LAYER_NAME WHERE NAME_2 = 'Western Urban'"

# Reproject a vector file (sf::st_transform)
ogr2ogr -t_srs EPSG:32628 output_utm28n.gpkg input_wgs84.gpkg
```

The project's district name is set in `R/config.R` (`adm_name`). Use the same
value in the SQL filter.

---

## 6. Running R Scripts from the Terminal

Each numbered script sources `scripts/00_setup.R` and `R/derive_params.R`
itself, so it can run on its own. A script still needs the outputs of the
earlier ones, so run them in order.

```bash
# Restore the package versions from renv.lock (once per machine)
Rscript -e "renv::restore()"

# Run one script
Rscript scripts/01_download_boundaries.R

# Run a one-line R check
Rscript -e "library(terra); r <- rast('data_processed/climate/chirps-v2.0.2015.01_freetown.tif'); print(r)"

# Render the Quarto report
quarto render reports/freetown_rainfall_floods.qmd
```

---

## 7. A Shell Script for the Whole Pipeline

Once the steps work one at a time, a shell script runs them in order and
stops at the first error.

```bash
#!/bin/bash
# run_pipeline.sh: run the Freetown analysis in order
# Usage: bash run_pipeline.sh

set -e    # stop at the first failing command

for script in \
  scripts/01_download_boundaries.R \
  scripts/02_download_climate.R \
  scripts/03_download_flood.R \
  scripts/04_download_supporting.R \
  scripts/05_process_climate.R \
  scripts/06_process_flood.R \
  scripts/07_analysis_rainfall.R \
  scripts/08_analysis_flood_exposure.R \
  scripts/10_plot_study_extent.R \
  scripts/11_audit_inputs.R \
  scripts/12_plot_health_floods.R
do
  echo "--- Running $script ---"
  Rscript "$script"
done

echo "--- Rendering report ---"
quarto render reports/freetown_rainfall_floods.qmd
echo "=== Pipeline complete ==="
```

```bash
chmod +x run_pipeline.sh     # make it executable (once)
./run_pipeline.sh            # run it
```

The project does not include this script. It is a starting point, and it
should list the same steps as the
[project README](../README.md#how-to-reproduce).

---

## 8. Git from the Terminal

The project repository is already initialised, so skip `git init`. Use these
commands to do from the terminal what the Positron Git pane does.

```bash
git status                            # what has changed?
git status -s                         # short format

git add scripts/05_process_climate.R  # stage one file
git add -A                            # stage everything

git commit -m "Describe the change"   # commit
git log --oneline                     # compact history

# Branches: try a change without touching the main line
git branch feature/new-data-source    # create a branch
git checkout feature/new-data-source  # switch to it
git checkout main                     # switch back
git merge feature/new-data-source     # merge it in

# Remote (GitHub)
git remote add origin https://github.com/YOUR_USERNAME/freetown-secondary-data.git
git push -u origin main
git pull origin main
```

---

## 9. Optional: Make

Make rebuilds only the outputs whose inputs have changed. This project does
not use Make yet. The sketch below shows how the dependencies would look.

```makefile
# Makefile: rebuild outputs whose inputs have changed
# Usage: make        (build what is out of date)
#        make clean  (remove the annual rainfall summary)

all: data_processed/climate/chirps_annual_summary.csv

data_processed/derived_params.rds: R/config.R scripts/01_download_boundaries.R
	Rscript scripts/01_download_boundaries.R

data_processed/climate/chirps_annual_summary.csv: data_processed/derived_params.rds scripts/02_download_climate.R scripts/05_process_climate.R
	Rscript scripts/02_download_climate.R
	Rscript scripts/05_process_climate.R

clean:
	rm -f data_processed/climate/chirps_annual_summary.csv
```

Make needs tab characters before each recipe line.

---

## Learning Resources

| Resource | Link | Why it helps |
|---|---|---|
| The Linux Command Line (free book) | https://linuxcommand.org/tlcl.php | Full introduction to the shell |
| Software Carpentry: The Unix Shell | https://swcarpentry.github.io/shell-novice/ | Short hands-on lessons |
| GDAL programs documentation | https://gdal.org/programs/ | Reference for every GDAL command-line tool |
| Geocomputation with R | https://r.geocompx.org/ | Spatial analysis in R, with worked examples |
| terra documentation | https://rspatial.org/ | Raster work in R |
| Happy Git with R | https://happygitwithr.com/ | Git and GitHub from RStudio or Positron |
| Quarto with R | https://quarto.org/docs/computations/r.html | Rendering reports with R code |

---

## Related Project Documents

- [Project README](../README.md): overview, data sources and how to run the pipeline
- [Input data audit](data_audit.md): checks on the study-area inputs
- [Project plan](project_plan.md): phases, decisions log and known limitations
- [Parallel clipping benchmark](benchmarks/README.md): sequential versus parallel timings
