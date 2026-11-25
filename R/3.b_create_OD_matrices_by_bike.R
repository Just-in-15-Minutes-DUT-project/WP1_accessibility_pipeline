
#------------------------------------------------------------------------#
#
#   WP1 Pipeline for measuring accessibility
#   Module 3b: Routing with profile bike
#
#   By: Tilio Clemenceau (tilio.clemenceau@univ-grenoble-alpes.fr) 
#     and Paolo Chevalier (paolo.chevalier@uab.cat) 
#   Date: 2025
#
#------------------------------------------------------------------------#

# This module creates optimal itineraries by bike between each snapped centroid
# and each facility in the database, and saves them in OD matrices.



create_OD_matrices_by_bike <- function(city) {

  message("Executing Module 3b: OD matrices by bike")

  # Check if Docker is installed and running
  check_docker()

  # Get the OSM network file name for this city
  osm_source <- parameters$osm_file[parameters$name == city]

  # Check that Module 1 has produced the "bike" network for this city
  check_osrm_network(city, "bike")

    # Pre-processing ----
  
  message("Pre-processing for the routing operation")
  
  # Importation of data
  grid = st_read(paste0("output/",city,"/snapping/grid_snapped.gpkg")) %>% 
    st_transform(., crs = 4326)
  
  facilities = st_read(paste0("data/",city,"/facilities.gpkg"))%>%
    st_transform(., crs = 4326)

  # Check that all facilities are points (the routing only accepts points)
  check_point_destinations(facilities, city)
  
  # OSRM local server (so the routing requests are sent to the software container
  # and not the API of the remote OSRM server)
  options(osrm.server = "http://127.0.0.1:5000/")
  
  # Creation of batches of 1000 origins to create partial OD matrices
  i1 = seq(0, nrow(grid), 1000)
  sb = data.frame(
    i1 = i1+1,
    i2 = c(i1[-c(1)], nrow(grid))
  )
  rm(i1)
  
  # Initialisation of the origin and destination dataframes
  ori = grid %>% 
    st_drop_geometry() %>% 
    st_as_sf(coords = c("x_snapped", "y_snapped")) %>%
    st_set_crs(4326)
  rownames(ori) = ori$id
  
  dst = facilities %>%
    arrange(cat2) %>%
    group_by(cat2) %>%
    mutate(row_in_cat2 = row_number()) %>%
    ungroup()
  rownames(dst) = paste(str_to_lower(dst$cat2), dst$row_in_cat2, sep="_")
  
  # destinations_table = dst %>% rownames_to_column("id") %>% select(id, cat2, cat1)
  # st_write(destinations_table, paste("output", city, "OD_matrices", "destinations_table.gpkg", sep = "/"), append = FALSE)
  # rm(destinations_table)
  
  # List of facility second level categories
  cat2_list = dst %>% st_drop_geometry() %>% select(cat2) %>% unlist() %>% unique()
  cat2_list_plurals = pluralise(cat2_list)
  ncat2 = cat2_list %>% length()
  
  
    # Routing with profile "bike" ----
  
  # Absolute path (necessary for Docker on Windows)
  abs_path = normalizePath(paste0("data/", city, "/osm/bike"))
  abs_path = gsub("\\\\", "/", abs_path)
  osrm_file = paste0(osm_source, ".osrm")
  
  # Freeing the routing port from any leftover OSRM container before starting
  free_osrm_port()

  # Launching the container
  cmd = paste(
    'cd', paste("data", city, "osm", "bike", sep = "\\"),
    paste0('&& docker run -d -p 5000:5000 -v "', abs_path, ':/data/bike" ghcr.io/project-osrm/osrm-backend osrm-routed --algorithm mld --max-table-size 10000 /data/bike/', osrm_file),
    sep = ' '
  )
  container_id = shell(cmd, intern = TRUE)
  
  # Waiting until the container has finished loading and is ready to answer
  wait_for_osrm_ready(container_id)
  
  {
    
    dir.create(paste("output", city, "OD_matrices", "bike", sep = "/"), recursive = TRUE, showWarnings = FALSE)
    
    start_time = Sys.time()
    message("Routing with the OSRM \"bike\" profile")

    # Share of origin-destination pairs without a route, for each cat2
    na_shares = c()

    # For each facility level 2 category,
    for (i in 1:ncat2) {
      
      # Extraction of the cat2 name
      cat2_vector = cat2_list[i]
      cat2_plural = cat2_list_plurals[i]
      
      # Extraction of the destinations of the cat2 considered
      dst_cat2 = dst %>% filter(cat2 == cat2_vector)
      
      # Initialisation of the OD matrix
      OD_matrix = cbind(
        as.data.frame(matrix(character(0), nrow = 0, ncol = 1)),
        as.data.frame(matrix(numeric(0), nrow = 0, ncol = nrow(dst_cat2)))
      )
      colnames(OD_matrix) = c("id", rownames(dst_cat2))
      
      # Printing of information in console
      message(paste0("Starting routing for ", cat2_plural))
      pb = txtProgressBar(min = 0, max = nrow(sb), char = "=", style = 3, width = 70)
      
      # For each batch of origins,
      for (j in 1:nrow(sb)){
        
        # Extraction of the origins of this batch
        ori_batch = ori[sb[j,"i1"]:sb[j,"i2"],]
        
        # Creating and sending the request to the container
        osrm_result = osrmTable(ori_batch, dst_cat2, measure = "distance", osrm.profile = "bike")
        
        # Putting the result into a partial OD matrix
        partial_OD_matrix = as.data.frame(osrm_result$distances / 1000) %>%
          rownames_to_column("id")
        
        # Adding this partial OD matrix to the general one
        OD_matrix = bind_rows(x = OD_matrix, y = partial_OD_matrix)
        
        # Updating progress
        setTxtProgressBar(pb, j)
        
      }
      
      # Saving the OD matrix for the cat2 considered
      message(paste("Routing finished for", paste0(cat2_plural, ":"), "saving OD_matrix", sep = " "))
      write.csv(
        OD_matrix,
        paste0(
          paste("output", city, "OD_matrices", "bike", "OD_matrix_", sep = "/"),
          cat2_plural,
          ".csv"
        ),
        row.names = FALSE
      )

      # Recording the share of pairs without a route
      na_shares[cat2_plural] = share_of_missing_routes(OD_matrix)

    }
    
    # Announcing the total processing time for the bike profile
    message("Routing finished with the OSRM 'bike' profile")
    end_time = Sys.time()
    processing_time_bike = as.numeric(difftime(end_time, start_time, units = "hours"))
    message(paste("Total processing time for that mode:", floor(processing_time_bike), "hours and", round((processing_time_bike-floor(processing_time_bike))*60), "minutes", sep = " "))
    
  }
  
  # Stopping and deleting the container
  stop_container(container_id)
  delete_container(container_id)

  # Stopping the pipeline if many routes are missing (corrupted network)
  check_missing_routes(na_shares, city, "bike")

  message("Execution of Module 3b over")
  
}
