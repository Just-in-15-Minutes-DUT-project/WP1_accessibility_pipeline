
#------------------------------------------------------------------------#
#
#   WP1 Pipeline for measuring accessibility
#   Module 6c: Mapping travel time to the closest facility of each type
#
#   By: Tilio Clemenceau (tilio.clemenceau@univ-grenoble-alpes.fr) 
#     and Paolo Chevalier (paolo.chevalier@uab.cat) 
#   Date: 2025
#
#------------------------------------------------------------------------#

# This module maps an accessibility indicator, the travel time to access 
# the closest of each cat2 of facilities.



make_map_time_to_access_closest_by_type <- function(city, params){
  
  message("Executing Module 6c: Mapping of travel time the closest facility of each type")
  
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
    dir_maps = paste0("output/",city,"/maps/trips_to_closest_facilities/by_cat2/", profile, "_", speed_kmh, "kmh")
    dir.create(dir_maps, recursive = TRUE, showWarnings = FALSE)
  
    # Importing the relevant file
    dir_indic <- file.path(paste0("output/", city, "/OD_extracted_data/closest_facilities"))
    closest_facilities <- read.csv(paste0(dir_indic, "/closest_facilities_", profile, "_duration", speed_kmh, "kmh.csv"), check.names = FALSE) %>% 
      pivot_wider(id_cols = id, names_from = cat2, values_from = duration)
  
    # Joining of the grid with accessibility data
    data = left_join(
      x = places %>% select(id),
      y = closest_facilities, 
      by = c("id" = "id")
    )
  
    cat2_list = closest_facilities %>% select(-id) %>% colnames()
  
    # For each cat1,
    for (j in 1:length(cat2_list)) {
      
      cat2 <- cat2_list[j]
      cat2_lower <- gsub("\\.", " ", tolower(cat2))
      
      # Discretise the variable
      data[[cat2]] = cut(data[[cat2]], c(seq(0,30,5)), right = FALSE, labels = c(paste0("< ",c(seq(5,30,5))," min")))
      levels(data[[cat2]]) = c(levels(data[[cat2]]), "≥ 30 min")
      data[[cat2]][is.na(data[[cat2]])] = "≥ 30 min"
      
      # Adapt the colour palette to the numbers of values
      number_of_values = length(levels(data[[cat2]]))
      colors = paletteer_c("ggthemes::Temperature Diverging", number_of_values)
      
      # Adapt the display to the length of the full city name
      if (nchar(name_full) > 15) {
        displayed_name = paste0("\n", name_full)
      } else {
        displayed_name = name_full
      }
      
      # Mapping
      plot = ggplot() +
        geom_sf(data = data, aes(fill = as.factor(.data[[cat2]])), col = NA) +
        geom_sf(data = area, col = "black", fill = NA, , linewidth = .3) +
        geom_sf(data = perimeter, col = "black", fill = NA, linewidth = 1) +
        scale_fill_manual(
          name = paste0("Trip to closest\n", cat2_lower),
          values = colors
        ) +
        annotation_scale(
          bar_cols = c("white"), location = "br", style = "ticks",
          pad_x = unit(1.5, "cm"), pad_y = unit(1, "cm")
        ) +
        labs(title = paste0("Access to facilities within the territory of ",  displayed_name),
             subtitle = paste0("Time to access the closest ", cat2_lower, " by ", profile, "\n(walking speed of ", speed_kmh, " km/h)"),
             caption = paste0("\n\n Source your database \nProjection: EPSG:", epsg, "\nTilio Clemenceau, 2025\n (We need to find a solution for collaborative authoring)")
        ) +
        my_set_theme(10, .0, .0)
      
      plot

      # Exportation
      path = paste0(dir_maps, "/time_to_access_closest_", str_replace_all(cat2_lower, " ", "_"), "_", profile, "_", speed_kmh, "kmh.png")
      ggsave(path, plot, bg="white", width=dimensions[1], height=dimensions[2])
      
    }
    
  }
  
  message("Execution of Module 6c over")
  
}
