# One production snapshot cycle. A dedicated scheduler/container invokes this script;
# the Shiny web process never starts network refresh work itself.
options(eag.no_refresh = TRUE)

script_arg <- grep("--file=", commandArgs(FALSE), value = TRUE)[1]
APP_DIR <- normalizePath(file.path(dirname(sub("--file=", "", script_arg)), ".."), winslash = "/")
suppressPackageStartupMessages({library(jsonlite); library(httr2); library(rlang)})
CATALOG <- fromJSON(file.path(APP_DIR, "data", "catalog.json"), simplifyVector = FALSE)
SDMX_BASE <- CATALOG$SDMX_BASE; AGENCY <- CATALOG$AGENCY
AREA_NAMES <- CATALOG$AREA_NAMES; FLOWS <- CATALOG$FLOWS
source(file.path(APP_DIR, "R", "sdmx.R"))

run_job <- function() {
  # A killed worker must not block refresh forever. Six hours is far beyond the normal
  # 15-25 minute build while still preventing overlapping jobs.
  if (dir.exists(SNAP_LOCK_DIR)) {
    age_h <- as.numeric(difftime(Sys.time(), file.info(SNAP_LOCK_DIR)$mtime, units = "hours"))
    if (is.finite(age_h) && age_h > 6) snapshot_lock_release()
  }
  if (!snapshot_lock_acquire()) {
    message("Snapshot worker already active; this cycle is a no-op")
    return(0L)
  }
  on.exit(snapshot_lock_release(), add = TRUE)

  files <- .snapshot_files()
  current <- snapshot_status()
  manifest <- if (file.exists(SNAP_MANIFEST_FILE))
    tryCatch(fromJSON(SNAP_MANIFEST_FILE, simplifyVector = FALSE), error = function(e) NULL) else NULL
  min_entries <- suppressWarnings(as.integer(Sys.getenv("EAG_SNAPSHOT_MIN_ENTRIES", "250")))
  if (is.na(min_entries)) min_entries <- 250L
  cold <- is.null(manifest) || !identical(as.character(manifest$end_period), default_end_period()) ||
    !isTRUE(current$contract_current) ||
    current$entries < min_entries ||
    current$readable < current$entries
  # Restarting a worker must not trigger an extra refresh within the weekly cycle.
  if (!cold && !is.null(current$success_age_hours) &&
      is.finite(current$success_age_hours) && current$success_age_hours < 7 * 24) {
    message("The complete snapshot is less than one week old; refresh is not due")
    return(0L)
  }
  script <- file.path(APP_DIR, "tools", if (cold) "build_snapshot.R" else "refresh_snapshot.R")
  log <- file.path(SNAP_DIR, "worker.log")
  state <- if (cold) "building" else "refreshing"
  write_snapshot_health(state, sprintf("Starting %s", basename(script)))
  status <- system2(file.path(R.home("bin"), "Rscript"), shQuote(script),
                    stdout = log, stderr = log, wait = TRUE)
  if (is.null(status)) status <- 0L
  if (status != 0L) {
    current <- snapshot_status()
    write_snapshot_health(if (current$entries > 0) "degraded" else "unhealthy",
                          sprintf("%s exited with status %d; see worker.log", basename(script), status),
                          max(1L, current$failures))
  }
  as.integer(status)
}

status <- tryCatch(run_job(), error = function(e) {
  try(write_snapshot_health("unhealthy", conditionMessage(e), 1L), silent = TRUE)
  message(conditionMessage(e))
  1L
})
quit(status = status)
