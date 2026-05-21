# Required R packages for carbon-emissions-pipeline
# Install with: install.packages(c(...))

required_packages <- c(
  "bigrquery",      # Google BigQuery integration
  "readr",          # Fast CSV reading
  "dplyr",          # Data manipulation
  "lubridate",      # Date handling
  "stringr",        # String operations
  "tidyr",          # Data tidying
  "shiny",          # Interactive dashboard
  "plotly",         # Interactive charts
  "ggplot2",        # Static charts
  "RColorBrewer",   # Colour palettes
  "testthat"        # Unit testing
)

# Run this to install all dependencies:
# install.packages(required_packages)
