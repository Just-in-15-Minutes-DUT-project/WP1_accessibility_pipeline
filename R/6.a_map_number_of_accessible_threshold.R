
#------------------------------------------------------------------------#
#
#   WP1 Pipeline for measuring accessibility
#   Module 6a: Mapping accessible facilities within 15 minutes
#
#   By: Tilio Clemenceau (tilio.clemenceau@univ-grenoble-alpes.fr) 
#     and Paolo Chevalier (paolo.chevalier@uab.cat) 
#   Date: 2025
#
#------------------------------------------------------------------------#

# This module maps an accessibility indicator, the number of cat2 of facilities
# accessible within 15 minutes.



make_map_n_facilities <- function(city, params){
  
  
  name_full <- parameters$name_full[parameters$name == city]
  epsg <- parameters$epsg[parameters$name == city]
  dimensions = c(parameters$width[parameters$name == city],
                 parameters$height[parameters$name == city]
                  )

  osm_source <- parameters$osm_file[parameters$name == city]
  
  message("Executing Module 6a: Mapping of facilities accessible within 15 minutes")
  
  # Importing the data necessary for mapping
  places = st_read(paste0("output/",city,"/snapping/grid_snapped.gpkg")) %>% st_make_valid() %>% st_transform(4326)
  area = st_read(paste0("data/",city,"/perimeter.gpkg")) %>% st_make_valid() %>% st_transform(4326)
  perimeter = area %>% st_union()
  
  # For each combination of mode and travel speed
  for (i in 1:nrow(params)) {
    
    profile = params[[i,"mode"]]
    speed_kmh = params[[i,"speed_kmh"]]
    dir_maps = paste0("output/",city,"/maps/number_of_accessible_types_15min/", profile, "_", speed_kmh, "kmh")
    dir.create(dir_maps, recursive = TRUE, showWarnings = FALSE)
    
    # Importing the relevant file
    dir_indic <- file.path(paste0("output/", city, "/accessibility_indicators/accessible_closest_facilities_15min"))
    n_accessible_cat2 <- read.csv(paste0(dir_indic, "/number_of_accessible_cat2_within_15min_threshold_indicator_", profile, "_", speed_kmh, "kmh.csv"), check.names = FALSE)
    
    # Joining of the grid with accessibility data
    data = left_join(
      x = places %>% select(id),
      y = n_accessible_cat2, 
      by = c("id" = "id")
    )
    
    cat1_list = n_accessible_cat2 %>% select(-id) %>% colnames()
    
    # For each cat1,
    for (j in 1:length(cat1_list)) {
      
      # Extraction of the cat1 name
      cat1 <- cat1_list[j]
      cat1_lower <- gsub("\\.", " ", tolower(cat1))
      
      # Number of values for the current category
      vals <- data %>% st_drop_geometry() %>% pull(cat1)
      lvls <- sort(unique(vals))
      lvls <- lvls[!is.na(lvls)]
      
      # Adapt the colour palette to the numbers of values
      colors <- rev(paletteer::paletteer_c("ggthemes::Temperature Diverging", max(lvls, na.rm = TRUE) + 1))
      colors <- colors[seq_along(lvls)]
      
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
          name = ifelse(
            cat1 == "Total",
            "Number of accessible\nfacility types",
            paste0("Number of accessible\nfacility types within\n", cat1_lower)
          ),
          values = colors
        ) +
        annotation_scale(
          bar_cols = c("white"), location = "br", style = "ticks",
          pad_x = unit(1.5, "cm"), pad_y = unit(1, "cm")
        ) +
        labs(title = paste0("Access to facilities within the territory of ", displayed_name),
             subtitle = ifelse(
               cat1 == "Total",
               paste0("Number of facility types accessible by ", profile, " in 15 minutes\n(walking speed of ", speed_kmh, " km/h)"),
               paste0("Number of types of ", cat1_lower, " accessible by ", profile, "\nin 15 minutes (walking speed of ", speed_kmh, " km/h)")
             ),
             caption = paste0("\n\n Source your database \nProjection: EPSG:", epsg, "\nTilio Clemenceau, 2025\n (We need to find a solution for collaborative authoring)")
        ) +
        my_set_theme(10, .0, .0)
      
      #plot
      
      # Exportation
      path = ifelse(
        cat1 == "Total",
        paste0(dir_maps, "/number_of_accessible_types_of_facilities_ALL_", profile, "_", speed_kmh, "kmh.png"),
        paste0(dir_maps, "/number_of_accessible_types_of_",str_replace_all(cat1_lower, " ", "_"),"_",profile,"_",speed_kmh,"kmh.png")
      )
      ggsave(path, plot, bg="white", width=dimensions[1], height=dimensions[2])
      
    }
    
  }
  
  message("Execution of Module 6a over")
  
}
