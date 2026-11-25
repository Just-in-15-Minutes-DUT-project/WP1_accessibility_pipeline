
#------------------------------------------------------------------------#
#
#   WP1 Pipeline for measuring accessibility
#   Module 1: OSRM preprocessing
#
#   By: Tilio Clemenceau (tilio.clemenceau@univ-grenoble-alpes.fr)
#     and Paolo Chevalier (paolo.chevalier@uab.cat) 
#   Date: 2025
#
#------------------------------------------------------------------------#

# This module pre-processes the OSM data in pbf format into a network usable to 
# run OSRM in a software container. The pre-processing operations carried out
# are detailed in this tutorial: 
# https://afi.io/blog/introduction-to-osrm-setting-up-osrm-backend-using-docker/



pre_process_OSM_data <- function(city) {
  
  message("Executing Module 1: OSM pre-processing")
  
  # Check if Docker is installed and running
  check_docker()

  # Get the names of the required files
  osm_source <- parameters$osm_file[parameters$name == city]

  osm_pbf_file = paste0(osm_source, ".osm.pbf")
  osrm_file = paste0(osm_source, ".osrm")
  pbf_path = file.path("data", city, "osm", osm_pbf_file)

  # Check that the OSM extract is where the module expects it
  if (!file.exists(pbf_path)) {
    stop("OSM file not found: ", pbf_path, call. = FALSE)
  }

  # OSRM profile used to build each network (one folder per network)
  profiles = c(foot = "foot.lua", bike = "bicycle.lua")

  # For each network,
  for (profile in names(profiles)) {

    message(paste0("Pre-processing the \"", profile, "\" network"))


      # File system ----

    # Creating the network folder and copying the OSM extract into it
    network_dir = file.path("data", city, "osm", profile)
    dir.create(network_dir, recursive = TRUE, showWarnings = FALSE)
    pbf_copy = file.path(network_dir, osm_pbf_file)
    if (!file.exists(pbf_copy) || file.size(pbf_copy) != file.size(pbf_path)) {
      file.copy(pbf_path, network_dir, overwrite = TRUE)
    }

    # Deleting the network files of any previous run, so that files coming from
    # two different runs can never be mixed (which corrupts the network)
    old_files = list.files(network_dir, full.names = TRUE)
    old_files = old_files[startsWith(basename(old_files), osrm_file)]
    if (length(old_files) > 0) {
      file.remove(old_files)
      message("Deleted ", length(old_files), " network files from a previous run")
    }


      # Pre-processing ----

    # Each step stops the pipeline if it fails (see run_osrm_step())

    # Extraction
    run_osrm_step(paste0("osrm_extraction_", profile), network_dir, profile,
                  paste0("osrm-extract -p /opt/", profiles[[profile]], " /data/", profile, "/", osm_pbf_file))

    # Partition
    run_osrm_step(paste0("osrm_partition_", profile), network_dir, profile,
                  paste0("osrm-partition /data/", profile, "/", osrm_file))

    # Customisation
    run_osrm_step(paste0("osrm_contraction_", profile), network_dir, profile,
                  paste0("osrm-customize /data/", profile, "/", osrm_file))

    # Final check that the network is complete
    check_osrm_network(city, profile)

  }

  message("Execution of Module 1 over")
  
}
