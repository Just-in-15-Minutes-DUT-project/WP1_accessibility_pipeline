
#------------------------------------------------------------------------#
#
#   WP1 Pipeline for measuring accessibility
#   Packages needed for the accessibility pipeline
#
#   By: Paolo Chevalier (paolo.chevalier@uab.cat) 
#     and Tilio Clemenceau (tilio.clemenceau@univ-grenoble-alpes.fr)
#   Date: 2025
#
#------------------------------------------------------------------------#



# We list all required packages
required_packages <- c(
  "jsonlite", "stringr", "tibble",
  "sf", "leaflet", "osrm", "tidyverse", "mapview",
  "webshot", "lwgeom", "paletteer", "ggplot2", "ggspatial", "dplyr", "tidyr",
  "ggthemes"
)


# Function to load each package (and install it if you do not have it installed)
install_and_load <- function(pkg) {
  if (!requireNamespace(pkg, quietly = TRUE)) {
    install.packages(pkg)
  }
  library(pkg, character.only = TRUE)
}

# We apply this function to each package
invisible(lapply(required_packages, install_and_load))
message("All packages have been loaded")

rm(list = c("required_packages", "install_and_load"))
