
#------------------------------------------------------------------------#
#
#   WP1 Pipeline for measuring accessibility
#   Main script
#
#   By: Paolo Chevalier (paolo.chevalier@uab.cat) 
#     and Tilio Clemenceau (tilio.clemenceau@univ-grenoble-alpes.fr)
#   Date: 2026
#
#------------------------------------------------------------------------#

rm(list=ls())

  # I. Loading ----
# We source all scripts to load all necessary packages, functions and modules into the environment.

    ## A. Packages -----

# First, we load the packages (the output folders are created later, at the start of run_pipeline())
source("R/00.a_packages.R")

    ## B. General functions -----

# Then, we load the general functions that we wrote, which are necessary for the functioning of the processing chain
source("R/00.b_functions.R")

    ## C. Modules ----

# Lastly, we load all the modules that make up the processing chain itself

      ### Module 1: Pre processing of OSM data ----
source("R/1_pre_process_osm_data.R")

      ### Module 2: Snapping of origins to the road network ----
source("R/2_snap_origins_to_network.R")
source("R/2alt_no_snapping.R")

      ### Module 3: Creation of OD matrices ----
source("R/3.a_create_OD_matrices_by_foot.R")
source("R/3.b_create_OD_matrices_by_bike.R")

      ### Module 4: Extract the closest facilities ----
source("R/4_extract_closest_facilities.R")

      ### Module 5: Compute the accessibility indicators ----
source("R/5_compute_accessibility_indicators.R")

      ### Module 6: Map the accessibility indicators ----
source("R/6.a_map_number_of_accessible_threshold.R")
source("R/6.b_map_max_of_trips_to_closest.R")
source("R/6.c_map_trip_to_closest.R")


      ### Module 7: Run the pipeline ----
source("R/7.run_the_pipeline.R")


  # II. Configuration ----

#Select the cities you want to run: 
# list you can use c("Grenoble","Sabadell","Malmo","Gothenburg","Koszalin","Bodrum", "Oslo")

cities <- c(
              "Grenoble",
             "Sabadell",
             "Malmo",
              "Oslo",
             "Bodrum"
            )

# We import the excel file you filled in, which contains the global parameters for all cities
parameters <- read.csv2("data/parameters.csv") %>%  
                filter(name %in% cities)

#Select the speed you want to simulate 

km_foot <- c(3,4,5,6,7)
km_bike <- c(10)

params <- get_speed(km_foot, km_bike)

  # III. Processing chain ----

 
 # Full pipeline
 # run_pipeline(cities, params)

 # Full pipeline with no snapping
 run_pipeline(cities, params, modules = c("1", "2alt", "3a","3b", "4", "5", "6a", "6b", "6c"))
 
 # Routing + indicators only
 #run_pipeline(cities, params, modules = c("3a","3b", "4", "5", "6a", "6b", "6c"))
 
 # # Re-run maps only
 # run_pipeline(cities, params, modules = c("6a", "6b", "6c"))
 # 
 # # Single city, single profile, for debugging
 # run_pipeline("Sabadell", params[1, ], modules = "4")




