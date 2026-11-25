# WP1 Accessibility Pipeline (JiM)

Authors: Tilio Clémenceau (PACTE, Université Grenoble Alpes) and Paolo Chevalier (GEMOTT, Universitat Autònoma de Barcelona)

For each cell of a grid covering a city, the pipeline measures the distance and the time, on foot and by bike, to the closest facility of each type (pharmacy, school, supermarket, park, and so on). The routing runs on OpenStreetMap with OSRM, in a Docker container on your computer. The pipeline produces origin–destination matrices, accessibility indicators for each cell, and maps.

The project applies it to five cities: Grenoble, Sabadell, Malmö, Oslo and Bodrum. **None of the scripts depends on the name of a city.** Any other city can be added with four input files and one line of parameters (see [Adding a new city](#adding-a-new-city)).

## Contents

* `main.R` : main script, loads the modules and runs the pipeline
* `R/00.a_packages.R` : packages
* `R/00.b_functions.R` : general functions, including the functions that read and check the input data of a city
* `R/1_pre_process_osm_data.R` : pre processing of OSM data
* `R/2_snap_origins_to_network.R` : snapping of origins to the road network
* `R/3.a_create_OD_matrices_by_foot.R` : OD matrices on foot
* `R/3.b_create_OD_matrices_by_bike.R` : OD matrices by bike
* `R/4_extract_closest_facilities.R` : extraction of the closest facilities
* `R/5_compute_accessibility_indicators.R` : computation of the accessibility indicators
* `R/6.a_map_number_of_accessible_threshold.R` : map of the number of facilities accessible within the threshold
* `R/6.b_map_max_of_trips_to_closest.R` : map of the maximum trip to the closest facilities
* `R/6.c_map_trip_to_closest.R` : map of the trip to the closest facility
* `R/7.run_the_pipeline.R` : `run_pipeline()` function chaining the modules
* `data/parameters.csv` : parameters by city, one row per city

## Requirements

* R (tested with R 4.5) and the packages loaded in `R/00.a_packages.R`.
* [Docker Desktop](https://www.docker.com/products/docker-desktop/), running. The OSRM image (`ghcr.io/project-osrm/osrm-backend`) is downloaded on first use. A large OSM extract needs several GB of memory: raise the limit in Docker Desktop (Settings > Resources) if Module 1 stops with exit status 137.
* Windows. The scripts start Docker with `shell()`, which only exists in R for Windows.
* A short path for the project folder, under about 100 characters (for example `C:/projects/jim/`). Some output files have paths of about 150 characters inside the project. Windows refuses paths longer than 260 characters, and Module 5 then stops with "cannot open file".

## Usage

Open the project at the repository root, since `main.R` uses relative paths (`R/...`, `data/...`). Cities and speeds are set in the Configuration section of `main.R`.

```r
# Full pipeline
run_pipeline(cities, params)

# Routing and indicators only
run_pipeline(cities, params, modules = c("3a", "3b", "4", "5", "6a", "6b", "6c"))

# Maps only
run_pipeline(cities, params, modules = c("6a", "6b", "6c"))
```

Module 1 only needs to run once per city, and again when the OSM extract changes.

## How the pipeline works

Each city is a name: the folder `data/{city}/`, a row of `data/parameters.csv` and the folder `output/{city}/`. The modules only use that name to build file paths.

1. **Module 1** turns the OSM extract into two OSRM networks, one on foot and one by bike.
2. **Module 2** snaps the centroid of each grid cell to the nearest point of the road network inside the cell. A cell with no road inside cannot be snapped and is left out.
3. **Modules 3a and 3b** compute the network distance from every snapped cell to every facility, with one matrix per facility type (`cat2`).
4. **Module 4** keeps the closest facility of each type for every cell. It converts the distance into a travel time for each speed.
5. **Module 5** computes the indicators for every cell:
   * the time to reach one facility of every type;
   * the time to reach 75% of the types;
   * the time to reach every type of each group (`cat1`);
   * the number of types within 15 minutes.
6. **Modules 6a to 6c** map these indicators.

| Module | Reads | Writes |
|---|---|---|
| 1 | `data/{city}/osm/{osm_file}.osm.pbf` | `data/{city}/osm/foot/`, `data/{city}/osm/bike/` |
| 2 | `data/{city}/perimeter.gpkg`, the grid, the roads of the OSM extract | `output/{city}/snapping/grid_snapped.gpkg`, `output/{city}/snapping/unsnapped_squares/` |
| 3a, 3b | `grid_snapped.gpkg`, `data/{city}/facilities.gpkg`, the OSRM networks | `output/{city}/OD_matrices/{foot,bike}/OD_matrix_{cat2}.csv`, `destinations_table.gpkg` |
| 4 | the OD matrices | `output/{city}/OD_extracted_data/closest_facilities/` |
| 5 | the closest facilities | `output/{city}/accessibility_indicators/` |
| 6a–6c | the indicators, `grid_snapped.gpkg`, `perimeter.gpkg` | `output/{city}/maps/` |

All the files are joined on the column `id` of the grid. `grid_snapped.gpkg` keeps every column of your grid (population, age groups, income…), so you can join any indicator back to the cells and their attributes.

Before running anything, `run_pipeline()` checks that every city has the input data that the selected modules need. It lists every problem at once, instead of stopping after hours of routing (see [step 7](#7-run-the-pipeline)).

## Adding a new city

You need four input files, in a folder named after the city, and one row in `data/parameters.csv`:

```
data/
├── parameters.csv                  one row per city
└── MyCity/
    ├── perimeter.gpkg              study area
    ├── grid.gpkg                   origins: one polygon per cell
    ├── facilities.gpkg             destinations: points with cat1 and cat2
    └── osm/
        └── myregion-260101.osm.pbf OpenStreetMap extract
```

The name of the folder must be the same as the `name` in `parameters.csv` and in `cities` in `main.R`. Avoid spaces and accents in it, because it is used in file paths.

All the files can be in any coordinate reference system, as long as they have one: the pipeline reprojects them. GeoPackage (`.gpkg`) is used here, but any format read by `sf::st_read()` works for the grid.

### 1. OpenStreetMap extract

* An `.osm.pbf` file covering the perimeter plus a margin. Trips may leave the study area, and Module 2 uses the roads up to 2 km beyond the perimeter.
* Where to get one:
  * [Geofabrik](https://download.geofabrik.de/) for regions and countries;
  * [BBBike](https://extract.bbbike.org/) for a custom area;
  * or cut a large extract with osmium: `osmium extract -b minlon,minlat,maxlon,maxlat region.osm.pbf -o myregion.osm.pbf`.
* The smaller the extract, the faster Module 1 runs and the less memory it needs.
* Optional: the Geofabrik road shapefile, in `osm/shp/gis_osm_roads_free_1.shp`. Module 2 uses it if it is there. Otherwise, Module 2 reads the roads (`highway=*`) directly from the `.osm.pbf`. On Bodrum, both give exactly the same snapped cells.

### 2. Perimeter: `perimeter.gpkg`

* Polygons or multipolygons.
* One feature or several, for example municipalities or districts. The study area is their union, and their boundaries are drawn as thin lines on the maps.
* If the features have names, put them in a column `name`.

### 3. Grid: the origins

* Polygons, one per cell, of any size. The project uses 100 m cells: the Eurostat population grid for the four European cities, and a WorldPop grid corrected with the cadastre for Bodrum.
* A column `id` with a unique identifier per cell. It is the key of every output.
* Optional: a population column, named in `pop_column` of `parameters.csv`.
  * Cells with no population (0 or empty) are not routed.
  * If the grid has no column `pop_total`, the population is copied to `pop_total` in `grid_snapped.gpkg`, the column used to weight the cells in later analyses.
* Which cells are used:
  * If the grid has a column `cities`, the cells where `cities` is the name of the city. This is for one grid file shared by several cities, as for the Eurostat grid of the project.
  * Otherwise, the cells that intersect the perimeter.
* By default the grid is `data/{city}/grid.gpkg`. Another file can be named in `grid_file`.

Module 2 snaps each cell to a road point *inside* the cell. Cells that no road crosses are left out, and they are listed in `output/{city}/snapping/unsnapped_squares/` (a GeoPackage and an HTML map). Look at this map. In the European cities, less than 1% of residents are left out. In Bodrum, where many 100 m cells hold houses without any mapped road, 13% are left out.

No population grid? A regular grid over the perimeter works. Leave `pop_column` empty and every cell is routed:

```r
library(sf)
perimeter <- st_read("data/MyCity/perimeter.gpkg")   # projected CRS, in metres
grid <- st_make_grid(perimeter, cellsize = 100) |>
  st_sf() |>
  st_filter(perimeter)
grid$id <- seq_len(nrow(grid))
st_write(grid, "data/MyCity/grid.gpkg")
```

### 4. Facilities: `facilities.gpkg`

* **Points only.** Convert polygons first, for example parks and hospitals: `st_point_on_surface()` or `st_centroid()`. The routing only accepts points.
* Two columns. Other columns are ignored.
  * `cat2`: the type of facility.
    * Each type gets its own OD matrix, its own indicator columns and its own map.
    * The names are used in file names: avoid `/ \ : * ? " < > |`.
    * Give them in the singular. They are put in the plural automatically ("Pharmacy" becomes `pharmacies`).
  * `cat1`: the group of the type. Each `cat2` belongs to one `cat1` only.


For example, the facilities of Sabadell:

| cat1 | cat2 |
|---|---|
| Education | Pre-school, Elementary school |
| Health | Primary health care provider, Dentist |
| Food stores | Supermarket, Local grocery store |
| Leisure | Library, Sport activities |
| Green space | Urban green spaces, Outdoor nature |

You can use your own types. Module 5 computes the indicators for whatever `cat1` and `cat2` it finds.

### 5. A row in `data/parameters.csv`

The separator is `;`.

| Column | Meaning | Example |
|---|---|---|
| `name` | name of the city, the same as the folder | `MyCity` |
| `name_full` | full name, used in the titles of the maps | `My City (Country)` |
| `epsg` | EPSG code shown in the captions of the maps | `25831` |
| `grid_resolution` | size of the cells in metres (for information) | `100` |
| `osm_file` | name of the OSM extract, without `.osm.pbf` | `myregion-260101` |
| `height`, `width` | size of the maps, in inches | `8`, `12` |
| `grid_file` | path of the grid from the project root. Empty: `data/{name}/grid.gpkg` | |
| `pop_column` | population column of the grid. Empty: every cell is routed | `population` |

```
MyCity;My City (Country);25831;100;myregion-260101;8;12;;population
```

For the cities of the project, `grid_file` points to the shared grids (`data/00a_European_Population/final_Eurostat_grid.gpkg` or `final_WorldPop_grid_Bodrum.gpkg`) with `pop_column` = `pop_eurostat`.

### 6. Speeds

The speeds are set in `main.R`: `km_foot <- c(3, 4, 5, 6, 7)` and `km_bike <- c(10)`. Modules 1 to 3 do not depend on the speeds. Modules 4 to 6 produce one set of results per speed. The 15-minute threshold is set in Module 5.

### 7. Run the pipeline

In `main.R`:

```r
cities <- c("MyCity")
```

then run `run_pipeline(cities, params)`. The input data are checked first. If something is missing or wrong, nothing runs, and you get the complete list of problems, for example:

```
Error: Missing or invalid input data:
MyCity:
  - OSM extract not found: data/MyCity/osm/myregion-260101.osm.pbf
  - the grid has no column id (one unique identifier per cell): data/MyCity/grid.gpkg
  - the facilities have no column cat2: data/MyCity/facilities.gpkg
  - facilities must contain POINT geometries, not POLYGON: data/MyCity/facilities.gpkg
```

The same check can be run on its own, once `main.R` has loaded the functions and `parameters`:

```r
check_city_inputs("MyCity", modules = c("1", "2", "3a", "3b"))
```

The routing (Modules 3a and 3b) takes most of the time. It grows with the number of cells times the number of facilities.

For a first try, use a small area: a few districts, a few hundred cells and a small OSM extract. Such a test runs from Module 1 to the maps in a few minutes.

## Notes

* cities of the project: Grenoble, Sabadell, Malmo, Oslo, Bodrum. Their input data (OSM extracts, grids, facilities) are not in the repository.
* default speeds : 3 to 7 km/h on foot, 10 km/h by bike
* output folders are created automatically at the start of `run_pipeline()`
