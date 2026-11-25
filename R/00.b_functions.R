
#------------------------------------------------------------------------#
#
#   WP1 Pipeline for measuring accessibility
#   General functions necessary for the processing chain
#
#   By: Paolo Chevalier (paolo.chevalier@uab.cat) 
#     and Tilio Clemenceau (tilio.clemenceau@univ-grenoble-alpes.fr)
#   Date: 2025
#
#------------------------------------------------------------------------#


  
  # Function for output directories ----
  
# This function creates the output directories for the targeted city, if they
# do not exist
create_output_directories <- function(city) {
  
  message(paste0("Creating output directories for ", city))
  
  # We list all necessary output directories
  dir_names <- c(paste0("output/",city,"/snapping/unsnapped_squares"), 
                 paste0("output/",city,"/OD_matrices"),
                 paste0("output/",city,"/OD_extracted_data/closest_facilities"),
                 paste0("output/",city,"/accessibility_indicators/maximum_of_trips_to_closest_facilities"),
                 paste0("output/",city,"/accessibility_indicators/accessible_closest_facilities_15min"),
                 paste0("output/",city,"/maps/number_of_accessible_types_15min"),
                 paste0("output/",city,"/maps/trips_to_closest_facilities"),
                 paste0("output/",city,"/maps/trips_to_closest_facilities/by_cat1-total"),
                 paste0("output/",city,"/maps/trips_to_closest_facilities/by_cat2")
  )
  
  
  
  # We iterate on each directory to if it exists, and if not, create it
  walk(dir_names, ~ {
    if (!dir.exists(.x)) {
      dir.create(.x, recursive = TRUE)
      message("Created: ", .x)
    } else {
      message("Already exists: ", .x)
    }
  })
  
  message("All ouput directories have been created or already exist")
  
}


  # Functions for character strings ----
  
# This function pluralises a character string depending on how it ends
get_plural <- function(word) {
  
  if (class(word) != "character") { 
    return()
  }
  
  if (str_sub(word, nchar(word), nchar(word)) == "y") {
    plural = paste0(str_to_lower(str_sub(word, 1, nchar(word)-1)), "ies")
  } else {
    plural = paste0(str_to_lower(word), "s")
  }
  
  return(plural)
  
}

# This function iterates on a vector of character strings to pluralise each of them 
# and return a vector of those plurals
pluralise <- function(vector) {
  
  plurals = c()
  
  for (word in vector) {
    plurals = c(plurals, get_plural(word))
  }
  
  return(plurals)
  
}



  # Function for software container management ----

# This function checks if Docker is currently installed and running
check_docker <- function() {
  
  message("Docker is necessary for this step")
  check = TRUE
  while (check) {
    message("Checking for Docker...")
    res <- tryCatch(
      {
        exit_code <- system2("docker", args = "info", stdout = FALSE, stderr = FALSE)
        exit_code
      },
      error = function(e) return(127)
    )
    
    if (res == 0) {
      message("✅ Docker is installed and running.\n")
      check = FALSE
    } else {
      if (res == 127) {
        message("❌ Docker is not installed.\n")
      } else {
        message("⚠️ Docker is installed but not running.\n")
      }
      readline("Press Enter in the console to check again")
    }
  }
}

# This function sends a shell command to stop a running software container,
# identified with its id
stop_container <- function(container_id) {
  cmd <- paste("docker stop", container_id)
  shell(cmd)
  message("Docker container stopped.")
}

# This function sends a shell command to delete a software container,
# identified with its id
delete_container <- function(container_id) {
  cmd <- paste("docker rm", container_id)
  shell(cmd)
  message("Docker container deleted.")
}

# This function stops and removes any OSRM routing container still present
# (e.g. left over from a previous, interrupted run) so the routing port is free
# before a new container is launched. Without it, "docker run" fails with status
# 125 (port already allocated) and the routing container cannot start.
free_osrm_port <- function() {
  ids <- suppressWarnings(shell("docker ps -aq --filter ancestor=ghcr.io/project-osrm/osrm-backend", intern = TRUE))
  ids <- ids[nzchar(trimws(ids))]
  for (id in ids) suppressWarnings(shell(paste("docker rm -f", trimws(id))))
  if (length(ids) > 0) message("Freed the routing port by removing ", length(ids), " leftover OSRM container(s).")
}

# This function waits until the OSRM server has finished loading the network and
# is ready to answer routing requests, instead of relying on a fixed sleep
# (which is sometimes too short and causes "Empty reply from server"). It polls
# the container logs for OSRM's readiness message, up to a timeout.
wait_for_osrm_ready <- function(container_id, timeout_sec = 180) {

  # If "docker run" failed, there is no container id: stop right away instead of
  # waiting for a server that will never start
  container_id <- trimws(container_id)
  container_id <- container_id[nzchar(container_id)]
  if (length(container_id) == 0) {
    stop("The OSRM container could not be started (\"docker run\" failed). ",
         "Check the warnings above.", call. = FALSE)
  }
  container_id <- tail(container_id, 1)

  message("Waiting for the OSRM server to be ready...")
  deadline <- Sys.time() + timeout_sec
  repeat {
    logs <- suppressWarnings(shell(paste("docker logs", container_id, "2>&1"), intern = TRUE))
    if (any(grepl("running and waiting for requests", logs, fixed = TRUE))) {
      message("OSRM server is ready.")
      return(invisible(TRUE))
    }
    # If the container has crashed (e.g. corrupted network files), stop right away
    running <- suppressWarnings(shell(paste('docker inspect -f "{{.State.Running}}"', container_id), intern = TRUE))
    if (!identical(trimws(running[1]), "true")) {
      stop("The OSRM container stopped before being ready. Last logs:\n",
           paste(tail(logs, 10), collapse = "\n"), call. = FALSE)
    }
    if (Sys.time() > deadline) {
      stop("OSRM server did not become ready within ", timeout_sec, " seconds.")
    }
    Sys.sleep(2)
  }
}

# This function checks that the OSRM network of a city has been pre-processed by
# Module 1 for a given profile ("foot" or "bike"), and stops with an explicit
# message otherwise. The ".osrm.cell_metrics" file is the last one written by
# Module 1 (osrm-customize step), so its presence means the network is complete.
check_osrm_network <- function(city, profile) {
  osm_source <- parameters$osm_file[parameters$name == city]
  network_dir <- file.path("data", city, "osm", profile)
  last_file <- file.path(network_dir, paste0(osm_source, ".osrm.cell_metrics"))
  if (!file.exists(last_file)) {
    stop("No complete OSRM \"", profile, "\" network for ", city, " in ", network_dir, ". ",
         "Run Module 1 for this city first: run_pipeline(\"", city, "\", params, modules = \"1\") ",
         "(it needs data/", city, "/osm/", osm_source, ".osm.pbf).", call. = FALSE)
  }
  invisible(TRUE)
}

# This function runs one OSRM pre-processing step (osrm-extract, osrm-partition
# or osrm-customize) in a software container, and stops the pipeline if the step
# fails, instead of silently going on with incomplete network files. A container
# left with the same name by an interrupted run is removed first: otherwise
# "docker run --name" refuses to start and the step is skipped without notice.
run_osrm_step <- function(container_name, network_dir, profile, osrm_command) {

  # Absolute path (necessary for Docker on Windows)
  abs_path <- gsub("\\\\", "/", normalizePath(network_dir))

  # Removing any leftover container with the same name
  suppressWarnings(shell(paste("docker rm -f", container_name), intern = TRUE, ignore.stderr = TRUE))

  # Running the step (--rm deletes the container once the step is over)
  cmd <- paste0('docker run --rm --name ', container_name, ' -t -v "', abs_path, ':/data/', profile,
                '" ghcr.io/project-osrm/osrm-backend ', osrm_command)
  status <- shell(cmd)

  if (status != 0) {
    stop("OSRM step failed (exit status ", status, "): ", osrm_command,
         if (status == 137) ". Docker ran out of memory: increase the memory allowed in Docker Desktop (Settings > Resources)." else "",
         call. = FALSE)
  }
  invisible(TRUE)
}

# This function measures the share of origin-destination pairs without a route
# (NA) in an OD matrix. On a sound network this share is 0%: NAs mean that the
# OSRM network is corrupted or incomplete (e.g. Module 1 interrupted).
share_of_missing_routes <- function(OD_matrix) {
  mean(is.na(as.matrix(OD_matrix[, -1, drop = FALSE])))
}

# This function reports, at the end of the routing, the share of missing routes
# for each cat2, and stops the pipeline if it exceeds a threshold (1% by default),
# so that the following modules are not run on wrong OD matrices.
check_missing_routes <- function(na_shares, city, profile, max_share = 0.01) {
  if (any(na_shares > 0)) {
    message("Share of origin-destination pairs without a route (", profile, "):")
    for (n in names(na_shares)[na_shares > 0]) {
      message("  ", n, ": ", round(100 * na_shares[[n]], 2), "%")
    }
  }
  if (any(na_shares > max_share)) {
    stop("More than ", 100 * max_share, "% of origin-destination pairs have no route for ",
         city, " (", profile, "). The OSRM network is probably corrupted: re-run Module 1 ",
         "for this city, then this module: run_pipeline(\"", city, "\", params, modules = \"1\")",
         call. = FALSE)
  }
  invisible(TRUE)
}

# This function checks that all facilities are points, because the routing
# (osrmTable) only accepts points as destinations. It stops before the routing
# starts, listing the cat2 with other geometries (e.g. polygons), instead of
# failing in the middle of the routing.
check_point_destinations <- function(facilities, city) {
  not_point <- st_geometry_type(facilities) != "POINT"
  if (any(not_point)) {
    counts <- table(facilities$cat2[not_point], as.character(st_geometry_type(facilities))[not_point])
    details <- paste0("  ", rownames(counts)[row(counts)], ": ", counts, " ", colnames(counts)[col(counts)])[counts > 0]
    stop("data/", city, "/facilities.gpkg contains ", sum(not_point), " facilities that are not points:\n",
         paste(details, collapse = "\n"),
         "\nConvert them to points (e.g. st_centroid()) before running the routing.", call. = FALSE)
  }
  invisible(TRUE)
}



  # Functions for user input for travel speeds ---

# This functions asks the user to input travel speeds with a given mode 
# to extract data from OD matrices 
ask_speeds <- function(mode) {
  
  if (mode == "foot") {speed_type = "walking"}
  else if (mode == "bike") {speed_type = "biking"} 
  else { 
    message("Error")
    break
  }
  speeds = numeric(0)
  
  repeat {
    input <- readline(prompt = "Enter a speed in km/h (or nothing to stop): ")
    
    # If the user just presses Enter, stop
    if (input == "") {
      break
    }
    
    # Try to convert to numeric
    num <- suppressWarnings(as.numeric(input))
    
    # If not a number ask again
    if (is.na(num)) {
      cat("❌ Please enter a valid number (or nothing to stop).\n")
      next
    }
    
    # Add to vector
    speeds <- c(speeds, num)
    next
  }
  
  return(speeds)
}

# This functions formats the user input for data extraction from OD matrices
get_speed_params <- function() {
  
  message("Please input the speeds in km/h which you would like to use for each mode for travel time calculations. If you want to skip a mode entirely, leave the field empty when prompted.")
  message(" ")
  
  params = data.frame(mode = character(0), speed = numeric(0))
  
  for (mode in c("foot", "bike")) {
    
    message(paste0("Speeds for mode \"", mode, "\""))
    
    speed_kmh <- ask_speeds(mode)
    if (length(speed_kmh) > 0) {
      params <- rbind(params, data.frame(mode, speed_kmh))
    }
    
  }
  
  message("Module 4 will be executed with the following parameters :")
  print(params)
  
  return(params)
}



  # Function for custom ggplot theme ----

# This function sets up custom parameters for the theme of ggplot2 graph or map
my_set_theme <- function(text_size, hjust_title, hjust_subtitle){
  
  my_theme <- ggplot2::theme_void() + 
    theme(
      legend.background = element_rect(fill = "transparent", color = NA),
      plot.title = element_text(hjust = hjust_title, size = text_size+5,face = "bold" ),
      plot.subtitle = element_text(hjust = hjust_subtitle, size = text_size+3),
      plot.margin = margin(0, 0, 0.2, 0, "cm"),
      plot.caption = element_text(face = "italic", size = text_size),
      panel.grid.major = element_line(colour = "white"),
      legend.text = element_text(size = text_size),
      legend.title = element_text(size = text_size+2)
    )
  
  return(my_theme)
  
}



  # Function to transform the projection of geographical data ----

# This function ensures the data considered is in the right projection and, 
# if necessary, corrects geometry errors
to_target_crs <- function(x, crs) {
  # set CRS if missing, otherwise transform only if different
  if (is.na(st_crs(x))) {
    x <- st_set_crs(x, crs)
  } else if (st_crs(x) != crs) {
    x <- st_transform(x, crs)
  }
  # optional: ensure valid geometries
  try(x <- st_make_valid(x), silent = TRUE)
  x
}



get_speed <- function(km_foot, km_bike){

  speed_kmh <- c(km_foot, km_bike)
  mode <- c(rep("foot", length(km_foot)), rep("bike", length(km_bike)))

  params <- data.frame(mode,
                       speed_kmh)

  return(params)

}

message("All functions have been loaded")
