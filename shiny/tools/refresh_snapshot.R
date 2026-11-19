# Refresh every snapshot entry in place. This script is invoked by snapshot_job.R,
# which owns the inter-process lock; run snapshot_job.R rather than this file directly.
options(eag.pace = 2.2, eag.no_refresh = TRUE)

script_arg <- grep("--file=", commandArgs(FALSE), value = TRUE)[1]
APP_DIR <- normalizePath(file.path(dirname(sub("--file=", "", script_arg)), ".."), winslash = "/")
suppressPackageStartupMessages({library(jsonlite); library(httr2); library(rlang)})
source(file.path(APP_DIR, "R", "catalog_runtime.R"))
CATALOG <- load_active_catalog()
SDMX_BASE <- CATALOG$SDMX_BASE; AGENCY <- CATALOG$AGENCY
AREA_NAMES <- CATALOG$AREA_NAMES; FLOWS <- CATALOG$FLOWS
source(file.path(APP_DIR, "R", "sdmx.R"))

manifest <- if (file.exists(SNAP_MANIFEST_FILE))
  tryCatch(fromJSON(SNAP_MANIFEST_FILE, simplifyVector = FALSE), error = function(e) NULL) else NULL
query_names <- if (is.null(manifest$queries)) character(0) else unlist(manifest$queries)
files <- if (length(query_names)) file.path(SNAP_DIR, query_names) else .snapshot_files()
if (!length(files)) {
  write_snapshot_health("initializing", "No entries exist; a full build is required")
  quit(status = 2)
}

write_snapshot_health("refreshing", sprintf("Refreshing %d entries", length(files)))
ok <- 0L; failed <- 0L; corrupt <- 0L
for (f in files) {
  e <- tryCatch(readRDS(f), error = function(err) NULL)
  if (is.null(e) || is.null(e$url)) {
    corrupt <- corrupt + 1L
    next
  }
  body <- tryCatch(.fetch_csv_network(e$url), error = function(err) err)
  if (inherits(body, "error")) {
    failed <- failed + 1L
    next
  }
  # A formerly populated query disappearing is a compatibility failure, not a
  # successful update that can erase the last usable observations.
  if (nzchar(e$body) && nrow(parse_csv(e$body)) > 0 &&
      (!nzchar(body) || nrow(parse_csv(body)) == 0)) {
    failed <- failed + 1L
    next
  }
  .write_rds_atomic(list(url = e$url, t = as.numeric(Sys.time()), body = body), f)
  ok <- ok + 1L
}

files_after <- files
readable <- vapply(files_after, function(f) {
  e <- tryCatch(readRDS(f), error = function(err) NULL)
  !is.null(e) && is.character(e$url) && length(e$url) == 1 && is.character(e$body)
}, logical(1))
expected <- suppressWarnings(as.integer(if (is.null(manifest$count)) length(files) else manifest$count))
coverage_ok <- length(files_after) >= expected && all(readable)

log_line <- sprintf("%s refreshed %d/%d; fetch failures=%d; corrupt=%d; coverage=%s",
                    format(Sys.time(), tz = "UTC", usetz = TRUE), ok, length(files),
                    failed, corrupt, if (coverage_ok) "ok" else "failed")
.atomic_replace(file.path(SNAP_DIR, "refresh.log"),
                function(tmp) writeLines(log_line, tmp, useBytes = TRUE))

if (failed == 0L && corrupt == 0L && coverage_ok) {
  .write_json_atomic(list(schema = 1L, end_period = default_end_period(),
                          contract_id = .snapshot_contract_id(),
                          count = length(files_after),
                          queries = sort(basename(files_after))), SNAP_MANIFEST_FILE)
  mark_snapshot_success()
  write_snapshot_health("ready", sprintf("Refreshed and validated %d entries", ok))
  cat(sprintf("refreshed %d/%d; validation clean\n", ok, length(files)))
  quit(status = 0)
}

msg <- sprintf("Refresh incomplete: %d fetch failures, %d corrupt entries; previous data retained",
               failed, corrupt)
write_snapshot_health(if (coverage_ok) "degraded" else "unhealthy", msg, failed + corrupt)
cat(msg, "\n")
quit(status = 1)
