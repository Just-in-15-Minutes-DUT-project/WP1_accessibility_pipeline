
#------------------------------------------------------------------------#
#
#   WP1 Pipeline for measuring accessibility
#   Run the pipeline script
#
#   By: Paolo Chevalier (paolo.chevalier@uab.cat) 
#     and Tilio Clemenceau (tilio.clemenceau@univ-grenoble-alpes.fr)
#   Date: 2026
#
#------------------------------------------------------------------------#



run_pipeline <- function(
    cities,
    params,
    modules = c("1", "2", "3a", "3b", "4", "5", "6a", "6b", "6c")
) {
  # Check whether a given module id is selected
  run <- function(id) id %in% modules
  results <- list()
  
  # Build all city × type × speed combinations
  combis      <- tidyr::crossing(city = cities, params)
  combis_foot <- dplyr::filter(combis, mode == "foot")
  combis_bike <- dplyr::filter(combis, mode == "bike")
  
  # Helper: split params data.frame into a list of one-row data.frames
  split_params <- function(df) split(df[, c("mode", "speed_kmh")], seq_len(nrow(df)))
  
  cli::cli_h1(
    "JiM Pipeline · {length(cities)} city/ies · {nrow(params)} profile(s) · modules: {paste(modules, collapse = ', ')}"
  )

  # -- 0. Output directories -------------------------------------------------
  # Create the output folders of each city (if they do not exist yet), whatever
  # the modules selected
  purrr::walk(cities, create_output_directories)

  # -- 1. Pre-processing -----------------------------------------------------
  if (run("1")) {
    cli::cli_h2("Module 1 · Pre-processing OSRM data")
    results$module_1 <- map(cities, pre_process_OSM_data)
    names(results$module_1) <- cities
  }
  
  # -- 2. Snapping -----------------------------------------------------------
  if (run("2")) {
    cli::cli_h2("Module 2 · Snapping")
    results$module_2 <- map(cities, lets_snap)
    names(results$module_2) <- cities
  } else if (run("2alt")) {
    cli::cli_h2("Module 2 · No Snapping")
    results$module_2 <- map(cities, lets_not_snap)
    names(results$module_2) <- cities
  }
  
  # -- 3a. Routing on foot ---------------------------------------------------
  if (run("3a")) {
    cli::cli_h2("Module 3a · Routing on foot")
    results$module_3a <- map(cities, create_OD_matrices_on_foot)
    names(results$module_3a) <- cities
  }
  
  # -- 3b. Routing by bike ---------------------------------------------------
  if (run("3b")) {
    cli::cli_h2("Module 3b · Routing by bike")
    results$module_3b <- map(cities, create_OD_matrices_by_bike)
    names(results$module_3b) <- cities
  }
  
  # -- 4. OD Data extraction -------------------------------------------------
  if (run("4")) {
    cli::cli_h2("Module 4 · OD Data extraction")
    results$module_4 <- map2(combis$city, split_params(combis),
                             extract_closest_facilities)
    names(results$module_4) <- paste0(combis$city, "_", combis$mode, "_", combis$speed_kmh)
  }
  
  # -- 5. Computing indicators -----------------------------------------------
  if (run("5")) {
    cli::cli_h2("Module 5 · Computing indicators")
    results$module_5 <- map2(combis$city, split_params(combis),
                             compute_accessibility_indicators)
    names(results$module_5) <- paste0(combis$city, "_", combis$mode, "_", combis$speed_kmh)
  }
  
  # -- 6a. Map: n facilities -------------------------------------------------
  if (run("6a")) {
    cli::cli_h2("Module 6a · Map: n facilities")
    results$module_6a <- map2(combis$city, split_params(combis),
                              make_map_n_facilities)
    names(results$module_6a) <- paste0(combis$city, "_", combis$mode, "_", combis$speed_kmh)
  }
  
  # -- 6b. Map: max duration -------------------------------------------------
  if (run("6b")) {
    cli::cli_h2("Module 6b · Map: max duration")
    results$module_6b <- map2(combis$city, split_params(combis),
                              make_map_max_duration)
    names(results$module_6b) <- paste0(combis$city, "_", combis$mode, "_", combis$speed_kmh)
  }
  
  # -- 6c. Map: time to closest by type -------------------------------------
  if (run("6c")) {
    cli::cli_h2("Module 6c · Map: time to access closest by type")
    results$module_6c <- map2(combis$city, split_params(combis),
                              make_map_time_to_access_closest_by_type)
    names(results$module_6c) <- paste0(combis$city, "_", combis$mode, "_", combis$speed_kmh)
  }
  
  cli::cli_alert_success("Pipeline complete · {nrow(combis)} combination(s) processed.")
  invisible(results)
}