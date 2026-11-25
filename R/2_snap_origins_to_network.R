
#------------------------------------------------------------------------#
#
#   WP1 Pipeline for measuring accessibility
#   Module 2: Snapping
#
#   By: Tilio Clemenceau (tilio.clemenceau@univ-grenoble-alpes.fr) 
#     and Paolo Chevalier (paolo.chevalier@uab.cat) 
#   Date: 2025
#
#------------------------------------------------------------------------#

# This module snaps each origin location (the centroids of the grid's cells)
# to the OSM road network to ensure the routing is conducted properly.



lets_snap <- function(city) {

  message("Executing Module 2: Snapping")  
  
    # Import the data ----
  
  message("Importing the data")

  # Study area perimeter
  perimeter = st_read(paste0("data/",city,"/perimeter.gpkg")) %>% 
    st_union() %>% 
    st_transform(., crs = 4326)
  
  # OSM road network
  roads = st_read(paste0("data/",city,"/osm/shp/gis_osm_roads_free_1.shp"))%>% 
    st_transform(., crs = 4326)
  roads = roads[lengths(st_intersects(roads, st_buffer(perimeter, 2000))) > 0,]
 
  # Grid
  if (city %in% c("Sabadell", "Malmo", "Gothenburg", "Oslo", "Grenoble")) {
    # Cities amb dades de Eurostat
    grid = st_read(paste0("data/00a_European_Population/final_Eurostat_grid.gpkg"))%>% 
              filter(cities == city & pop_eurostat > 0)
    
  } else if (city %in% c("Bodrum")) {
    # Cities outside Eurostat (Bodrum) and cities without population counts
    grid = st_read(paste0("data/00a_European_Population/final_WorldPop_grid_Bodrum.gpkg"))%>% 
      filter(cities == city & pop_eurostat > 0)
    
#  } else if (city %in% c("Grenoble")) {
#    # Cities outside Eurostat (Bodrum) and cities without population counts
#    grid = st_read(paste0("data/",city,"/grid.gpkg"))%>% 
#      st_transform(., crs = 4326)
    
  } else {
    message("PROBLEMOS")
  }
  
  
  grid = grid %>% 
    st_transform(., crs = 4326)
  
    # Snapping operation ----
  
      ## Preprocessing ----
  
  message("Preprocessing for the snapping operation")
  
  # Each square centroid will be snapped to the OSM road network using the
  # resolution of the grid as the maximum snapping distance.
  
  # We cut each road into 20-meter pieces, and extract their vertices, to ensure
  # the centroid is snapped as close as possible to its original position.
  # The spatial join with the grid allows to register in which square each vertex
  # is located, and thus to consider only the vertices located within a square
  #  when snapping its centroid.
  road_vertices = roads %>% 
    st_segmentize(dfMaxLength = 20) %>% # Densification of the network
    st_cast("MULTIPOINT") %>% # Extraction of the vertices
    st_cast("POINT") %>%
    st_join( # Spatial join with the grid
      grid %>% select(id),
      join = st_intersects,
      left = FALSE
    ) 
  
  # Extraction of the centroids of the grid's cells
  places = grid
  places_centroids = 
    st_as_sf(
      st_centroid(
        places
      )
    )
  
  places$x_snapped = NA
  places$y_snapped = NA
  places$distance = 0
  
  
      ## Snapping of each square centroid to the closest point on the road network ----
  
  message("Starting the snapping of grid centroids to the road network")
  
  {
    
    start_time = Sys.time()
    
    pb = txtProgressBar(min = 0, max = nrow(places), char = "=", style = 3, width = 70)
    
    # For each square,
    for(i in 1:nrow(places)){
      
      # We extract the vertices located within it
      square_id = places[i, "id"] %>% st_drop_geometry() %>% unlist()
      vertices_to_consider = road_vertices %>% filter(id == square_id)
      
      # If there are any,
      if (nrow(vertices_to_consider) > 0) {
        
        # We locate the nearest and measure the distance to it
        ind_i = st_nearest_feature(places_centroids[i,], vertices_to_consider)
        distance = as.numeric(st_distance(places_centroids[i,], vertices_to_consider[ind_i,]))
        
        # And register the snapped location and snapping distance in the centroids dataframe
        places[i, "distance"] = distance
        places[i, c("x_snapped", "y_snapped")] = st_coordinates(vertices_to_consider[ind_i, ])[,1:2]
        
      }
      
      setTxtProgressBar(pb, i)
      
    }
    
    # When the snapping is done, we notify the user and announce the processing time
    end_time = Sys.time()
    snapping_processing_time = as.numeric(difftime(end_time, start_time, units = "hours"))
    message(paste("Total processing time for the snapping operation:", floor(snapping_processing_time), "hours and", round((snapping_processing_time-floor(snapping_processing_time))*60), "minutes", sep = " "))
    
    rm(list=c("start_time","end_time","distance","ind_i","vertices_to_consider","i","pb"))
    
  }
  
  ## C. Post-processing ----
  
  message("Maping and deletion of unsnapped squares")
  
  # Deletion of unsnapped squares
  unsnapped_squares = places %>% filter(is.na(x_snapped))
  places_filtered = places %>% 
    filter(!is.na(x_snapped)) %>% 
    select(-distance)
  
  roads_union = st_union(roads)
  
  if ("ind" %in% names(grid)) {
    popup_content <- ~paste0("<strong>Nombre d'individus : ", round(ind), "</strong>")
  } else {
    popup_content <- NULL
  }
  
  unsnapped_squares_map = leaflet() %>%
    addTiles(options = tileOptions(opacity = 0.3)) %>%
    addPolylines(
      data = roads_union,
      color = "#444444", weight = 1
    ) %>%
    addPolygons(
      data = unsnapped_squares,
      fillColor = "#16008a", weight = 1, fillOpacity = 1,
      popup = popup_content
    )
  
  message("Exportation of the processed data")
  
  # Exportation
  st_write(
    places_filtered, 
    paste0("output/",city,"/snapping/grid_snapped.gpkg"),
    append = FALSE
  )
  st_write(
    unsnapped_squares, 
    paste0("output/",city,"/snapping/unsnapped_squares/unsnapped_squares.gpkg"),
    append = FALSE
  )
  mapview::mapshot(
    x = unsnapped_squares_map,
    url =   paste0("output/",city,"/snapping/unsnapped_squares/unsnapped_squares.html"),
  )
  
  message("Execution of Module 2 over")
  
}
