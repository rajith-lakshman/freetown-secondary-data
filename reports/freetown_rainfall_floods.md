# Historical Rainfall Patterns and Flood Exposure in Freetown, Sierra Leone
Rajith Lakshman
December 2026

- [Introduction](#introduction)
  - [Data Sources](#data-sources)
- [Freetown in Context](#freetown-in-context)
- [Rainfall Climatology](#rainfall-climatology)
  - [Annual Rainfall](#annual-rainfall)
  - [Seasonal Cycle](#seasonal-cycle)
  - [Calendar Heatmap](#calendar-heatmap)
- [Extreme Rainfall Events](#extreme-rainfall-events)
- [Flood Events](#flood-events)
  - [Event Timeline](#event-timeline)
  - [Rainfall–Flood Relationship](#rainfallflood-relationship)
- [Population Exposure](#population-exposure)
- [Health Facilities and Flood
  Exposure](#health-facilities-and-flood-exposure)
- [Discussion](#discussion)
  - [Key Findings](#key-findings)
  - [Resolution constraints](#resolution-constraints)
  - [Limitations](#limitations)
  - [Climate Resilience Implications](#climate-resilience-implications)
- [Methods and Reproducibility](#methods-and-reproducibility)
  - [Session Information](#session-information)
- [References](#references)

# Introduction

Freetown is the capital and largest city of Sierra Leone, with a
population of about 1.04 million in the study box (WorldPop 2020). The
city sits on the Sierra Leone Peninsula, flanked to the north and east
by steep hills (exceeding 800 m) and to the west and south by the
Atlantic Ocean. This topography creates acute vulnerability to flash
flooding: intense rainfall on the hills generates rapid runoff that
funnels through the city’s drainage channels and low-lying coastal
areas.

Freetown receives among the highest annual rainfall totals of any
capital city in the world — typically 3,000–4,000 mm per year —
concentrated almost entirely in a **June–October wet season** driven by
the West African Monsoon (ITCZ migration). The 2017 mudslide and
flooding event, which killed over 1,000 people and displaced tens of
thousands, illustrates the devastating consequences of extreme rainfall
on a city with inadequate drainage infrastructure and high residential
density on steep slopes.

This report examines:

1.  Historical rainfall patterns using CHIRPS satellite-gauge merged
    precipitation data
2.  Extreme rainfall events over the period 2015–2025
3.  The relationship between rainfall extremes and recorded flood events
4.  Flood-exposed populations and health infrastructure

## Data Sources

| Dataset | Period | Resolution | Source |
|----|----|----|----|
| CHIRPS Daily/Monthly | 2015–2025 | ~5.5 km | UCSB CHG |
| DFO Flood Archive | 1985–2023 | Event points | Dartmouth Flood Obs. |
| SRTM Elevation | 2000 | ~30 m | NASA/USGS via elevatr |
| WorldPop | 2020 | 100 m | WorldPop Project |
| JRC Global Surface Water | 1984–2021 | 30 m | JRC/Google |
| OSM health facilities | Current | Points | HOT OpenStreetMap export via HDX |

------------------------------------------------------------------------

# Freetown in Context

<div id="fig-context">

![](freetown_rainfall_floods_files/figure-commonmark/fig-context-1.png)

Figure 1: Location of Freetown and administrative boundaries of Sierra
Leone

</div>

------------------------------------------------------------------------

# Rainfall Climatology

## Annual Rainfall

<div id="fig-annual">

![](freetown_rainfall_floods_files/figure-commonmark/fig-annual-1.png)

Figure 2: Annual rainfall totals at Freetown (hydrological years,
May–April)

</div>

## Seasonal Cycle

<div id="fig-seasonal">

![](freetown_rainfall_floods_files/figure-commonmark/fig-seasonal-1.png)

Figure 3: Mean monthly rainfall at Freetown with 10th–90th percentile
envelope

</div>

## Calendar Heatmap

<div id="fig-heatmap">

![](freetown_rainfall_floods_files/figure-commonmark/fig-heatmap-1.png)

Figure 4: Monthly rainfall as a calendar heatmap — darker = wetter

</div>

------------------------------------------------------------------------

# Extreme Rainfall Events

<div id="tbl-extreme">

Table 1: Top 20 wettest months at Freetown (CHIRPS, 2015–2025)

<div class="cell-output-display">

| Date       | Year | Month | Rainfall (mm) |
|:-----------|-----:|:------|--------------:|
| 2019-08-01 | 2019 | Aug   |          1374 |
| 2016-07-01 | 2016 | Jul   |          1295 |
| 2017-08-01 | 2017 | Aug   |          1209 |
| 2019-07-01 | 2019 | Jul   |          1152 |
| 2024-07-01 | 2024 | Jul   |          1136 |
| 2023-07-01 | 2023 | Jul   |          1133 |
| 2022-08-01 | 2022 | Aug   |          1017 |

</div>

</div>

------------------------------------------------------------------------

# Flood Events

## Event Timeline

<div id="fig-flood-timeline">

![](freetown_rainfall_floods_files/figure-commonmark/fig-flood-timeline-1.png)

Figure 5: Flood events in Sierra Leone (Dartmouth Flood Observatory)

</div>

## Rainfall–Flood Relationship

<div id="fig-flood-rain">

![](freetown_rainfall_floods_files/figure-commonmark/fig-flood-rain-1.png)

Figure 6: Monthly rainfall vs flood severity for DFO events

</div>

------------------------------------------------------------------------

# Population Exposure

<div id="tbl-exposure">

Table 2: Estimated population in flood-prone areas of Freetown

<div class="cell-output-display">

| Total Population | Exposed Population | Percentage Exposed (%) |
|:-----------------|:-------------------|:-----------------------|
| 1,035,376        | 344,428            | 33.27%                 |

</div>

</div>

------------------------------------------------------------------------

------------------------------------------------------------------------

# Health Facilities and Flood Exposure

The map places the health facilities inside the study box against the
flood-prone land mask (land cells only), and shows the Dartmouth Flood
Observatory events recorded across the country. A facility counts as on
flood-prone land when its location falls in a flood-prone cell. The
proxy is coarse, so the counts show where to look rather than how much
risk each facility faces. The code is in
`scripts/12_plot_health_floods.R`.

<div id="fig-health-flood">

![](freetown_rainfall_floods_files/figure-commonmark/fig-health-flood-1.png)

Figure 7: Health facilities in the study box by flood-prone land status
(left), and DFO flood events in Sierra Leone (right)

</div>

<div id="tbl-health-flood">

Table 3: Health facilities in the derived study box by flood-prone land
status

<div class="cell-output-display">

| Area | Health facilities | On flood-prone land | Share on flood-prone land (%) |
|:---|---:|---:|---:|
| Western Urban (derived bbox) | 82 | 25 | 30.5 |

</div>

</div>

# Discussion

## Key Findings

1.  **Rainfall climatology**: Freetown receives most of its annual
    rainfall between May and October, with August typically the wettest
    month (mean 916 mm in the CHIRPS series). The CHIRPS cell at the
    study-area centre averages 3,564 mm per hydrological year over 2015
    to 2024 (ten complete years).

2.  **Extreme events**: Monthly totals above the 95th percentile (995 mm
    at this cell) occurred in July or August in six years: 2016, 2017,
    2019, 2022, 2023 and 2024. Such months are the main candidates for
    triggering flash floods, although monthly totals cannot show the
    short bursts of rain that usually cause flash floods.

3.  **Flood event record**: The DFO archive lists seven flood events for
    Sierra Leone between 2002 and 2023. None of their footprint
    centroids lies inside the study box, and the footprints are national
    in scale. The archive gives 400 deaths for August 2017; other
    published accounts of the combined mudslide and flooding report more
    than 1,000 deaths.

4.  **Population exposure**: Of the 1.04 million people in the study box
    (WorldPop 2020), about 344,000 (33%) live on land that the proxy
    flags as flood-prone (elevation below 20 m or JRC surface water
    occurrence above 25%, land only). The proxy ignores drainage and how
    water moves across the terrain, so the figure shows where exposure
    is concentrated rather than who was flooded.

5.  **Health facilities**: 25 of the 82 health facilities in the study
    box (31%) lie on flood-prone land (see the health and flood
    section).

## Resolution constraints

This analysis operates at city level and above. The approximately 5 km
resolution of CHIRPS rainfall data means that neighbouring settlements
within a city share essentially the same rainfall signal. Similarly, DFO
flood event footprints are national-scale extents that cannot
discriminate between individual neighbourhoods. Settlement-level
disaster-risk assessment requires higher-resolution data sources and
field-based observation that are beyond the scope of this pipeline.

## Limitations

- CHIRPS is a gridded, satellite-gauge merged product at ~5.5 km
  resolution. Sub-district variability and orographic effects on the
  Sierra Leone Peninsula hills are likely underestimated.
- DFO events are largely based on news reports and may undercount
  smaller, localised floods.
- The flood-prone mask used here (elevation \< 20 m OR JRC GSW \> 25%)
  is a simple proxy. A proper assessment would require a hydrodynamic
  model.
- WorldPop 2020 figures do not capture post-2017 population
  redistribution.

## Climate Resilience Implications

Freetown’s flood risk is a function of three interacting factors:
**rainfall intensity**, **terrain** (steep hills draining to narrow
coastal plains), and **exposure** (dense settlement in flood-prone
areas). Climate projections for West Africa generally suggest
intensification of wet season rainfall extremes, even if total annual
precipitation remains similar. This implies increasing flood frequency
and severity without adaptation measures.

Priority interventions suggested by the data include:

- Early warning systems linked to real-time rainfall monitoring
- Drainage infrastructure upgrades in identified low-elevation zones
- Resettlement or retrofit of housing in highest-risk areas
- Strengthening health facility resilience in flood-exposed locations

------------------------------------------------------------------------

# Methods and Reproducibility

This report was produced using R and Quarto. All code is available at
[GitHub](https://github.com/YOUR_USERNAME/freetown-secondary-data). The
package environment is managed with `renv` (see `renv.lock`).

To reproduce:

``` bash
git clone https://github.com/YOUR_USERNAME/freetown-secondary-data.git
cd freetown-secondary-data
Rscript -e "renv::restore()"
Rscript scripts/00_setup.R
# ... run scripts 01–08 in order ...
quarto render reports/freetown_rainfall_floods.qmd --to gfm
```

## Session Information

    R version 4.6.2 (2026-10-29)
    Platform: x86_64-pc-linux-gnu
    Running under: Ubuntu 24.04.5 LTS

    Matrix products: default
    BLAS:   /usr/lib/x86_64-linux-gnu/blas/libblas.so.3.12.0 
    LAPACK: /usr/lib/x86_64-linux-gnu/lapack/liblapack.so.3.12.0  LAPACK version 3.12.0

    locale:
     [1] LC_CTYPE=en_US.UTF-8       LC_NUMERIC=C              
     [3] LC_TIME=en_US.UTF-8        LC_COLLATE=en_US.UTF-8    
     [5] LC_MONETARY=en_US.UTF-8    LC_MESSAGES=en_US.UTF-8   
     [7] LC_PAPER=en_US.UTF-8       LC_NAME=C                 
     [9] LC_ADDRESS=C               LC_TELEPHONE=C            
    [11] LC_MEASUREMENT=en_US.UTF-8 LC_IDENTIFICATION=C       

    time zone: Europe/London
    tzcode source: system (glibc)

    attached base packages:
    [1] stats     graphics  grDevices datasets  utils     methods   base     

    other attached packages:
     [1] patchwork_1.3.2 scales_1.4.0    knitr_1.52      tmap_4.4-1     
     [5] terra_1.9-50    sf_1.1-3        lubridate_1.9.5 forcats_1.0.1  
     [9] stringr_1.6.0   dplyr_1.2.1     purrr_1.2.2     readr_2.2.0    
    [13] tidyr_1.3.2     tibble_3.3.1    ggplot2_4.0.4   tidyverse_2.0.0
    [17] here_1.0.2     

    loaded via a namespace (and not attached):
      [1] DBI_1.3.0            geodata_0.6-9        httr2_1.3.0         
      [4] gridExtra_2.3.1      tmaptools_3.3        s2_1.1.13           
      [7] logger_0.4.3         rlang_1.3.0          magrittr_2.0.5      
     [10] leaflet.extras_2.1.0 snakecase_0.11.1     otel_0.3.0          
     [13] e1071_1.7-17         compiler_4.6.2       png_0.1-9           
     [16] systemfonts_1.3.6    vctrs_0.7.3          ecmwfr_2.0.3        
     [19] crayon_1.5.3         pkgconfig_2.0.3      wk_0.9.5            
     [22] fastmap_1.2.0        labeling_0.4.3       lwgeom_0.2-17       
     [25] leafem_0.2.5         rmarkdown_2.32       tzdb_0.5.0          
     [28] spacesXYZ_1.6-0      ragg_1.5.2           bit_4.6.0           
     [31] xfun_0.62            cachem_1.1.0         jsonlite_2.0.0      
     [34] parallel_4.6.2       R6_2.6.1             stringi_1.8.9       
     [37] RColorBrewer_1.1-3   stars_0.7-4          Rcpp_1.1.2          
     [40] base64enc_0.1-6      R.utils_2.13.0       timechange_0.4.0    
     [43] tidyselect_1.2.1     rstudioapi_0.19.0    abind_1.4-8         
     [46] yaml_2.3.12          viridis_0.6.5        maptiles_0.13.0     
     [49] codetools_0.2-20     curl_8.1.0           osmdata_0.4.1       
     [52] lattice_0.23-1       leafsync_0.1.0       withr_3.0.3         
     [55] S7_0.2.2             elevatr_0.99.1       evaluate_1.0.5      
     [58] units_1.0-1          proxy_0.4-29         xml2_1.6.0          
     [61] pillar_1.11.1        KernSmooth_2.23-27   renv_1.3.1          
     [64] generics_0.1.4       vroom_1.7.1          rprojroot_2.1.1     
     [67] sp_2.2-4             hms_1.1.4            class_7.3-24        
     [70] glue_1.8.1           janitor_2.2.1        tools_4.6.2         
     [73] leaflegend_1.3.0     data.table_1.18.6.1  fs_2.1.0            
     [76] XML_3.99-0.25        grid_4.6.2           crosstalk_1.2.2     
     [79] colorspace_2.1-4     cols4all_0.10        raster_3.6-32       
     [82] cli_3.6.6            rappdirs_0.3.4       kableExtra_1.4.1    
     [85] textshaping_1.1.0    viridisLite_0.4.3    svglite_2.3.0       
     [88] gt_1.4.0             gtable_0.3.6         R.methodsS3_1.8.2   
     [91] digest_0.6.39        progressr_1.1.0      classInt_0.4-11     
     [94] htmlwidgets_1.6.4    farver_2.1.2         memoise_2.0.1       
     [97] htmltools_0.5.9      R.oo_1.27.1          lifecycle_1.0.5     
    [100] leaflet_2.2.3        bit64_4.8.6         

------------------------------------------------------------------------

# References

- Funk, C., Peterson, P., Landsfeld, M., et al. (2015). The climate
  hazards infrared precipitation with stations — a new environmental
  record for monitoring extremes. *Scientific Data*, 2, 150066.
- Tellman, B., Sullivan, J.A., Kuhn, C., et al. (2021). Satellite
  imaging reveals increased proportion of population exposed to floods.
  *Nature*, 596, 80–86.
- Pekel, J.F., Cottam, A., Gorelick, N., et al. (2016). High-resolution
  mapping of global surface water and its long-term changes. *Nature*,
  540, 418–422.
- WorldPop (www.worldpop.org), School of Geography and Environmental
  Science, University of Southampton.
