# Refresh every snapshot entry in place (re-fetch its URL; keep the old copy when a
# fetch fails). Spawned daily by the running app (see global.R) as a DETACHED process,
# so users are never blocked; can also be run manually or from cron.
#   Rscript tools/refresh_snapshot.R
options(eag.pace = 2.2)   # slow pacing — this touches every query in one run

# Locate the app dir from the script path (cwd is not guaranteed when spawned).
APP_DIR <- normalizePath(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(FALSE), value = TRUE)[1])), ".."), winslash = "/")
suppressPackageStartupMessages({library(jsonlite); library(httr2)})
CATALOG <- fromJSON(file.path(APP_DIR, "data", "catalog.json"), simplifyVector = FALSE)
SDMX_BASE <- CATALOG$SDMX_BASE; AGENCY <- CATALOG$AGENCY
AREA_NAMES <- CATALOG$AREA_NAMES; FLOWS <- CATALOG$FLOWS
source(file.path(APP_DIR, "R", "sdmx.R"))

files <- list.files(SNAP_DIR, pattern = "^q_.*\\.rds$", full.names = TRUE)
ok <- 0; failed <- 0
for (f in files) {
  e <- tryCatch(readRDS(f), error = function(err) NULL)
  if (is.null(e) || is.null(e$url)) next
  body <- tryCatch(.fetch_csv_network(e$url), error = function(err) err)
  if (inherits(body, "error")) { failed <- failed + 1; next }   # keep the previous copy
  saveRDS(list(url = e$url, t = as.numeric(Sys.time()), body = body), f)
  ok <- ok + 1
}
file.create(file.path(SNAP_DIR, ".last_refresh"))
writeLines(sprintf("%s  refreshed %d/%d entries (%d kept previous copy)",
                   format(Sys.time()), ok, length(files), failed),
           file.path(SNAP_DIR, "refresh.log"))
cat(sprintf("refreshed %d/%d, failed %d\n", ok, length(files), failed))
