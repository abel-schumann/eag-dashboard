# One production snapshot cycle. A dedicated scheduler/container invokes this script;
# the Shiny web process never starts network refresh work itself.
options(eag.no_refresh = TRUE)

script_arg <- grep("--file=", commandArgs(FALSE), value = TRUE)[1]
APP_DIR <- normalizePath(file.path(dirname(sub("--file=", "", script_arg)), ".."), winslash = "/")
suppressPackageStartupMessages({library(jsonlite); library(httr2); library(rlang)})
source(file.path(APP_DIR, "R", "catalog_runtime.R"))
CATALOG <- load_active_catalog()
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
  # Build a separate generation. Neither metadata nor partially refreshed data
  # become visible to readers until the atomic pointer switch below.
  generation <- paste0("generation-", format(Sys.time(), "%Y%m%d%H%M%S"), "-", Sys.getpid())
  staging <- tempfile(paste0(generation, "-"), tmpdir = SNAP_ROOT)
  generation <- basename(staging)
  dir.create(staging, recursive = TRUE)
  candidate <- file.path(staging, "catalog.json")
  .write_json_atomic(CATALOG, candidate)
  python <- Sys.which("python3")
  if (!nzchar(python)) python <- Sys.which("python")
  if (!nzchar(python)) stop("Python 3 is required for automatic OECD metadata updates")
  log <- file.path(SNAP_ROOT, "worker.log")
  write_snapshot_health("refreshing", "Checking OECD versions and building a complete snapshot generation")
  status <- system2(python, c(shQuote(file.path(APP_DIR, "tools", "update_catalog.py")),
                              "--refresh", "--catalog", shQuote(candidate)),
                    stdout = log, stderr = log)
  if (status != 0L) stop("OECD metadata update failed; previous generation retained; see worker.log")
  # Reuse cached bodies to enumerate coverage cheaply. A subsequent full refresh
  # replaces every body from the API before this generation can become active.
  files <- .snapshot_files()
  if (length(files) && !all(file.copy(files, staging))) stop("Could not seed the snapshot generation")
  previous_dir <- Sys.getenv("EAG_SNAPSHOT_DIR", unset = NA_character_)
  previous_catalog <- Sys.getenv("EAG_CATALOG_FILE", unset = NA_character_)
  on.exit({
    if (is.na(previous_dir)) Sys.unsetenv("EAG_SNAPSHOT_DIR") else Sys.setenv(EAG_SNAPSHOT_DIR = previous_dir)
    if (is.na(previous_catalog)) Sys.unsetenv("EAG_CATALOG_FILE") else Sys.setenv(EAG_CATALOG_FILE = previous_catalog)
  }, add = TRUE)
  Sys.setenv(EAG_SNAPSHOT_DIR = staging, EAG_CATALOG_FILE = candidate)
  for (script in c("build_snapshot.R", "refresh_snapshot.R")) {
    status <- system2(file.path(R.home("bin"), "Rscript"),
      shQuote(file.path(APP_DIR, "tools", script)), stdout = log, stderr = log)
    if (status != 0L) break
  }
  # Restore the reader context before health checks or publication.
  Sys.unsetenv(c("EAG_SNAPSHOT_DIR", "EAG_CATALOG_FILE"))
  if (status == 0L) {
    manifest <- fromJSON(file.path(staging, "manifest.json"), simplifyVector = FALSE)
    if (!length(manifest$queries) || !file.exists(file.path(staging, ".last_success")))
      stop("Candidate generation has no complete refreshed manifest")
    .write_json_atomic(list(generation = generation), file.path(SNAP_ROOT, "active.json"))
    sync_snapshot_generation()
    write_snapshot_health("ready", "Published a complete snapshot with current OECD metadata")
  } else {
    write_snapshot_health(if (current$entries > 0) "degraded" else "unhealthy",
      "Snapshot update failed; previous generation retained; see worker.log", 1L)
  }
  as.integer(status)
}

status <- tryCatch(run_job(), error = function(e) {
  previous <- tryCatch(snapshot_status(), error = function(err) NULL)
  state <- if (!is.null(previous) && previous$entries > 0 &&
               previous$readable == previous$entries) "degraded" else "unhealthy"
  try(write_snapshot_health(state, conditionMessage(e), 1L), silent = TRUE)
  message(conditionMessage(e))
  1L
})
quit(status = status)
