
#------------------------------------------------------------------------#
#
#   WP1 Pipeline for measuring accessibility
#   Module 4: Extracting closest facilities
#
#   By: Tilio Clemenceau (tilio.clemenceau@univ-grenoble-alpes.fr) 
#     and Paolo Chevalier (paolo.chevalier@uab.cat) 
#   Date: 2025
#
#------------------------------------------------------------------------#

# This module extracts the closest facilities of each cat2 and distance and 
# transport time thereto from each origin location.



extract_closest_facilities <- function(city, params) {
  
  message("Executing Module 4: Extraction of closest facilities")
  
  # Data importation ----
  
  destinations_table = st_read(paste0("output/",city,"/OD_matrices/destinations_table.gpkg")) %>% 
    st_drop_geometry()
  
  cat2_list = destinations_table %>% select(cat2) %>% unlist() %>% unique()
  cat2_list_plurals = pluralise(cat2_list)
  ncat2 = cat2_list %>% length()
  
  grid = st_read(paste0("output/",city,"/snapping/grid_snapped.gpkg"))
  
  
  # Extraction for each profile ----
  
  # Printing a message to announce the profiles selected for data extraction
  profiles_list = params %>% select(mode) %>% unlist() %>% unique()
  if (length(profiles_list) == 0) {
    message("No profile selected")
    break
  } else {
    msg = "Extracting closest facilities for profile"
    if (length(profiles_list) == 1){
      msg = paste0(msg, " \"", profiles_list, "\"")
    } else {
      msg = paste0(msg, "s \"", profiles_list[1], "\" and \"", profiles_list[2], "\"")
    }
    message(msg)
  }
  
  # For each profile,
  for (profile in profiles_list){
    
    message(paste0("Starting extraction for profile \"", profile, "\""))
    
    # Extraction of the closest facility of each cat2 for each starting location
    closest_facilities = data.frame()
    pb = txtProgressBar(min = 0, max = length(cat2_list), char = "=", style = 3, width = 70)
    
    # For each cat2
    for (i in seq_along(cat2_list)) {
      
      # We extract its name
      cat2 <- str_to_lower(cat2_list[i])
      cat2_plural <- cat2_list_plurals[i]
      
      # We retrieve the corresponding OD matrix
      path <- file.path(paste0("output/",city,"/OD_matrices/",profile,"/OD_matrix_", cat2_plural, ".csv"))
      data <- read.csv(path, check.names = FALSE)
      
      # We join with the table of destinations to retrieve the cat2 and cat1 of each facility
      data_long <- data %>% 
        pivot_longer(
          cols = starts_with(cat2),
          names_to = "id_facility",
          values_to = "distance"
        ) %>%
        left_join(destinations_table, by = c("id_facility" = "id"))
      
      # We extract the closest facility of this cat2 from each starting location
      closest_facilities_i <- data_long %>%
        group_by(id) %>%
        arrange(distance) %>%
        slice(1) %>%
        select(id, cat2, cat1, distance, id_facility)
      
      # We add the data to the general table
      closest_facilities <- bind_rows(closest_facilities, closest_facilities_i)
      
      setTxtProgressBar(pb, i)
    }
    
    close(pb)
    message(paste0("Extraction done"))
    
    # Saving distance file
    out_dir <- file.path(paste0("output/",city,"/OD_extracted_data/closest_facilities"))
    dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
    
    dist_path <- file.path(out_dir, paste0("closest_facilities_", profile, "_distance.csv"))
    write.csv(closest_facilities, dist_path, row.names = FALSE)
    
    # We convert the distances to the closest facilities to travel times
    message("Conversion into travel times")
    speeds_list = params %>% filter(mode == profile) %>% select(speed_kmh) %>% unlist()
   
    # For each chosen travel speed,
    for (speed_kmh in speeds_list) {
      
      # We convert the distance in km/h to a duration in minutes 
      closest_facilities_duration <- closest_facilities %>%
        mutate(duration = distance / speed_kmh * 60) %>%
        relocate(duration, .after = distance) %>%
        select(-distance)
      
      # Saving the duration file
      duration_path <- file.path(out_dir, paste0("closest_facilities_", profile, "_duration", speed_kmh, "kmh.csv"))
      write.csv(closest_facilities_duration, duration_path, row.names = FALSE)
      
    }
    
    message(paste0("Finished extraction and conversion for profile \"", profile, "\""))
    
  }
  
  message("Execution of Module 4 over")
  
}
