
#------------------------------------------------------------------------#
#
#   WP1 Pipeline for measuring accessibility
#   Module 5: Computing accessibility indicators
#
#   By: Tilio Clemenceau (tilio.clemenceau@univ-grenoble-alpes.fr) 
#     and Paolo Chevalier (paolo.chevalier@uab.cat) 
#   Date: 2025
#
#------------------------------------------------------------------------#

# This module computes accessibility indicators based on the data extracted from OD matrices,
# based on the distance and travel time to the closest facilities, as well as a threshold of 15 minutes. 



compute_accessibility_indicators <- function(city, params) {

  message("Executing Module 5: Computation of accessibility indicators")

  # Setting up output folders
  dir_max <- file.path(paste0("output/",city,"/accessibility_indicators/maximum_of_trips_to_closest_facilities"))
  dir_thresh <- file.path(paste0("output/",city,"/accessibility_indicators/accessible_closest_facilities_15min"))
  dir.create(dir_max, recursive = TRUE, showWarnings = FALSE)
  dir.create(dir_thresh, recursive = TRUE, showWarnings = FALSE)
  
  profiles_list = params %>% select(mode) %>% unlist() %>% unique()
  
  # For each selected profile, 
  for (profile in profiles_list) {
  
    message(paste0("Computing indicators for profile \"", profile, "\""))
    
    
      # Indicators based on distances ----
    
    message("Based on distances")
    
    # Reading the distances file
    distance_file = paste0("output/",city,"/OD_extracted_data/closest_facilities/closest_facilities_", profile, "_distance.csv")
    dist_df <- read.csv(distance_file)
    
    
        ## Computing: distance to the closest facilities ----
    
    # Maximum: distance to access one facility of each cat2
    max_total <- dist_df %>%
      group_by(id) %>%
      summarise(access_ind = max(distance)) %>%
      mutate(cat1 = "Total")
    
    # Q3: distance to access 75% of the set of facilities
    max_q3 <- dist_df %>%
      group_by(id) %>%
      summarise(access_ind = quantile(distance, 0.75)) %>%
      mutate(cat1 = "Q3")
    
    # Maximum within cat1: distance to access one facility of each cat2 within each cat1
    max_cat <- dist_df %>%
      group_by(id, cat1) %>%
      summarise(access_ind = max(distance), .groups = "drop")
    
    # Binding all indicators in a single dataframe and exporting ----
    max_distance <- bind_rows(max_cat, max_q3, max_total) %>%
      arrange(id) %>%
      pivot_wider(names_from = cat1, values_from = access_ind)
    write.csv(max_distance, file.path(dir_max, paste0("max_of_distances_indicator_", profile, ".csv")), row.names = FALSE)
    
    
      # Indicators based on travel times ----
    
    message("Based on travel times")
    
    speeds_list = params %>% filter(mode == profile) %>% select(speed_kmh) %>% unlist()
    
    # For each selected travel speed for this profile,
    for (speed_kmh in speeds_list) {
      
      # Reading the travel times file
      travel_time_file = paste0("output/",city,"/OD_extracted_data/closest_facilities/closest_facilities_", profile, "_duration", speed_kmh, "kmh.csv")
      tt_df <- read.csv(travel_time_file)
    
      
          ## Computing: travel time to the closest facilities ----
      
      # Maximum: travel time to access one facility of each cat2
      max_total_tt <- tt_df %>%
        group_by(id) %>%
        summarise(access_ind = max(duration)) %>%
        mutate(cat1 = "Total")
      
      # Q3: travel time to access 75% of the set of facilities
      max_q3_tt <- tt_df %>%
        group_by(id) %>%
        summarise(access_ind = quantile(duration, 0.75)) %>%
        mutate(cat1 = "Q3")
      
      # Maximum within cat1: travel time to access one facility of each cat2 within each cat1
      max_cat_tt <- tt_df %>%
        group_by(id, cat1) %>%
        summarise(access_ind = max(duration), .groups = "drop")
      
      # Binding all indicators in a single dataframe and exporting
      max_tt <- bind_rows(max_cat_tt, max_q3_tt, max_total_tt) %>%
        arrange(id) %>%
        pivot_wider(names_from = cat1, values_from = access_ind)
      write.csv(max_tt, file.path(dir_max, paste0("max_of_travel_times_indicator_", profile, "_", speed_kmh, "kmh.csv")), row.names = FALSE)
    
      
          ## Computing: accessible facilities within a threshold of 15 minutes ----
      
      # Number of accessible cat2 within 15 minutes within each cat1
      n_accessible <- tt_df %>%
        group_by(id, cat1) %>%
        summarise(n = sum(duration < 15), .groups = "drop")
      
      # Adding a Total: number of accessible cat2 irrespective of cat1
      total_accessible <- n_accessible %>%
        group_by(id) %>%
        summarise(n = sum(n), .groups = "drop") %>%
        mutate(cat1 = "Total")
      
      # Pivoting the dataframe into a wide format to add a 0 when a cat1 is completely inaccessible
      n_accessible <- bind_rows(n_accessible, total_accessible) %>%
        pivot_wider(
          names_from = cat1,
          values_from = n,
          values_fill = 0
        )
      
      # Exporting
      write.csv(n_accessible, file.path(dir_thresh, paste0("number_of_accessible_cat2_within_15min_threshold_indicator_", profile, "_", speed_kmh, "kmh.csv")), row.names = FALSE)
      
    }
    
  }

  message("Execution of Module 5 over")
  
}

