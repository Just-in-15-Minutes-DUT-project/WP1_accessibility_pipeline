
#------------------------------------------------------------------------#
#
#   WP1 Pipeline for measuring accessibility
#   Module 6b: Mapping travel time to a variety of facilities
#
#   By: Tilio Clemenceau (tilio.clemenceau@univ-grenoble-alpes.fr) 
#     and Paolo Chevalier (paolo.chevalier@uab.cat) 
#   Date: 2025
#
#------------------------------------------------------------------------#

# This module maps an accessibility indicator, the travel time to access 
# all or a variety of cat2 of facilities.



make_map_max_duration <- function(city, params){
  
  message("Executing Module 6b: Mapping of travel time to a variety of facilities")
  
  name_full <- parameters$name_full[parameters$name == city]
  epsg <- parameters$epsg[parameters$name == city]
  dimensions = c(parameters$width[parameters$name == city],
                 parameters$height[parameters$name == city]
  )
  
  # Importing the data necessary for mapping
  places = st_read(paste0("output/",city,"/snapping/grid_snapped.gpkg")) %>% st_make_valid() %>% st_transform(4326)
  area = st_read(paste0("data/",city,"/perimeter.gpkg")) %>% st_make_valid() %>% st_transform(4326)
  perimeter = area %>% st_union()
  
  # For each combination of mode and travel speed
  for (i in 1:nrow(params)) {
    
    profile = params[[i,"mode"]]
    speed_kmh = params[[i,"speed_kmh"]]
    dir_maps = paste0("output/",city,"/maps/trips_to_closest_facilities/by_cat1-total/", profile, "_", speed_kmh, "kmh")
    dir.create(dir_maps, recursive = TRUE, showWarnings = FALSE)
    
    # Importing the relevant file
    dir_indic <- file.path(paste0("output/", city, "/accessibility_indicators/maximum_of_trips_to_closest_facilities"))
    max_travel_times <- read.csv(paste0(dir_indic, "/max_of_travel_times_indicator_", profile, "_", speed_kmh, "kmh.csv"), check.names = FALSE)
  
    # Joining of the grid with accessibility data
    data = left_join(
      x = places %>% select(id),
      y = max_travel_times, 
      by = c("id" = "id")
    )
    
    cat1_list = max_travel_times %>% select(-id) %>% colnames()
  
    # For each cat1,
    for (j in 1:length(cat1_list)) {
      
      # Extraction of the cat1 name
      cat1 <- cat1_list[j]
      cat1_lower <- gsub("\\.", " ", tolower(cat1))
      
      # Discretise the variable
      data[[cat1]] = cut(data[[cat1]], c(seq(0,30,5)), right = FALSE, labels = c(paste0("< ",c(seq(5,30,5))," min")))
      levels(data[[cat1]]) = c(levels(data[[cat1]]), "≥ 30 min")
      data[[cat1]][is.na(data[[cat1]])] = "≥ 30 min"
      
      # Adapt the colour palette to the numbers of values
      number_of_values = length(levels(data[[cat1]]))
      colors = paletteer_c("ggthemes::Temperature Diverging", number_of_values)
      
      # Adapt the display to the length of the full city name
      if (nchar(name_full) > 15) {
        displayed_name = paste0("\n", name_full)
      } else {
        displayed_name = name_full
      }
      
      # Mapping
      plot = ggplot() +
        geom_sf(data = data, aes(fill = as.factor(.data[[cat1]])), col = NA) +
        geom_sf(data = area, col = "black", fill = NA, , linewidth = .3) +
        geom_sf(data = perimeter, col = "black", fill = NA, linewidth = .8) +
        scale_fill_manual(
          name = ifelse(cat1 == "Q3",
                        "Q3 of trips\nto closest facilities",
                        "Maximum of trips\nto closest facilities"
          ),
          values = colors
        ) +
        annotation_scale(
          bar_cols = c("white"), location = "br", style = "ticks",
          pad_x = unit(1.5, "cm"), pad_y = unit(1, "cm")
        ) +
        
        labs(title = paste0("Access to facilities within the territory of ",  displayed_name),
             subtitle = case_when(
               cat1 == "Total" ~ paste0("Time to access all types of facilities by ", profile, "\n(walking speed of ", speed_kmh, " km/h)"),
               cat1 == "Q3" ~ paste0("Time to access 75% of all types of facilities by ", profile, "\n(walking speed of ", speed_kmh, " km/h)"),
               .default = paste0("Time to access all types of ", cat1_lower, " by ", profile, "\n(walking speed of ", speed_kmh, " km/h)")
             ),
             caption = paste0("\n\n Source your database \nProjection: EPSG:", epsg ,"\nTilio Clemenceau, 2025\n (We need to find a solution for collaborative authoring)")
        ) +
        my_set_theme(10, .0, .0)
      
      #plot
        
      # Exportation
      path = case_when(
        cat1 == "Total" ~ paste0(dir_maps, "/time_to_access_all_types_", profile, "_", speed_kmh, "kmh.png"),
        cat1 == "Q3" ~ paste0(dir_maps, "/time_to_access_75_perc_of_types_", profile, "_", speed_kmh, "kmh.png"),
        .default = paste0(dir_maps, "/time_to_access_all_types_of_", str_replace_all(cat1_lower, " ", "_"), "_", profile, "_", speed_kmh, "kmh.png")
      )
      ggsave(path, plot, bg="white", width=dimensions[1], height=dimensions[2])
      
    }
    
  }
  
  message("Execution of Module 6b over")
  
}
