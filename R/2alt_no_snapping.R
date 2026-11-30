
#------------------------------------------------------------------------#
#
#   WP1 Pipeline for measuring accessibility
#   Module 2 alternative : No spanning
#
#------------------------------------------------------------------------#




lets_not_snap <- function(city) {
  
  message("Executing Module 2alt: Grid preparation without snapping")  
  
  # Import the data ----
  
  message("Importing the data")
  
  # Study area perimeter
  perimeter = st_read(paste0("data/",city,"/perimeter.gpkg")) %>% 
    st_union() %>% 
    st_transform(., crs = 4326)
  
  # Grid
  grid = st_read(paste0("data/",city,"/grid.gpkg")) %>% 
    st_transform(., crs = 4326)
  
  
  # Extract centroid coordinates as substitute for snapped coordinates
  
  message("Extracting centroid coordinates")
  
  places = grid

  places$x_snapped = NA
  places$y_snapped = NA
  
  for(i in 1:nrow(places)){
    
    places[i, c("x_snapped", "y_snapped")] = st_coordinates(st_transform(st_centroid(places[i,]), 4326))
    
  }
  
  # Exportation
  st_write(
    places, 
    paste0("output/",city,"/snapping/grid_snapped.gpkg"),
    append = FALSE
  )
  
}
