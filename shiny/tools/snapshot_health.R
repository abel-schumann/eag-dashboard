# CLI readiness probe. Exit 0 when a complete snapshot can be served, non-zero while
# bootstrapping or when coverage/readability validation fails.
script_arg <- grep("--file=", commandArgs(FALSE), value = TRUE)[1]
APP_DIR <- normalizePath(file.path(dirname(sub("--file=", "", script_arg)), ".."), winslash = "/")
suppressPackageStartupMessages({library(jsonlite); library(httr2); library(rlang)})
CATALOG <- fromJSON(file.path(APP_DIR, "data", "catalog.json"), simplifyVector = FALSE)
SDMX_BASE <- CATALOG$SDMX_BASE; AGENCY <- CATALOG$AGENCY
AREA_NAMES <- CATALOG$AREA_NAMES; FLOWS <- CATALOG$FLOWS
source(file.path(APP_DIR, "R", "sdmx.R"))
h <- snapshot_status()
cat(toJSON(h, auto_unbox = TRUE, null = "null"), "\n")
quit(status = if (h$status %in% c("ready", "degraded") && h$entries > 0 && h$readable == h$entries) 0 else 1)
