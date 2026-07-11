# Introspect echarts4r API + smoke-test the SDMX pipeline. Run from shiny/ dir.
library(echarts4r)
ex <- getNamespaceExports("echarts4r")
want <- c("e_add_nested", "e_add", "e_bar_", "e_line_", "e_bar",
          "e_flip_coords", "e_toolbox_feature", "e_add_nested_data")
cat("== echarts4r function availability ==\n")
for (f in want) cat(sprintf("  %-18s %s\n", f, f %in% ex))
cat("  e_add* variants:", paste(grep("^e_add", ex, value = TRUE), collapse = ", "), "\n\n")

suppressPackageStartupMessages({library(jsonlite); library(httr2)})
APP_DIR <- normalizePath(".", winslash = "/")
CATALOG <- fromJSON(file.path(APP_DIR, "data", "catalog.json"), simplifyVector = FALSE)
SDMX_BASE <- CATALOG$SDMX_BASE; AGENCY <- CATALOG$AGENCY
AREA_NAMES <- CATALOG$AREA_NAMES; FLOWS <- CATALOG$FLOWS
source("R/sdmx.R")

cat("== SDMX pipeline ==\n")
cat("  build_key:",
    build_key("attainment", list(SEX = "_T", AGE = "Y25T34", ATTAINMENT_LEV = "ISCED11A_5T8")), "\n")
rows <- fetch_data("attainment",
                   list(SEX = "_T", AGE = "Y25T34", ATTAINMENT_LEV = "ISCED11A_5T8"), start = "2015")
cat("  rows:", nrow(rows), " cols:", paste(head(names(rows), 8), collapse = ","), "\n")
lat <- latest_by_area(rows)
cat("  areas:", nrow(lat), " DEU:", lba_value(lat, "DEU"), "(", lba_year(lat, "DEU"), ")",
    " OECD:", lba_value(lat, "OECD"), "\n")
cat("DONE\n")
