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
ok <- 0L; failed <- 0L; corrupt <- 0L; emptied <- character()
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
  # A formerly populated query coming back empty must not erase the last published
  # observations. Keep the previous body untouched (its fetch time `t` stays, so
  # freshness is reported honestly) and list it for review. One withdrawn series no
  # longer vetoes every future refresh; many at once (EAG_SNAPSHOT_MAX_EMPTIED) still
  # blocks publication, because that points to an API or metadata break.
  if (nzchar(e$body) && nrow(parse_csv(e$body)) > 0 &&
      (!nzchar(body) || nrow(parse_csv(body)) == 0)) {
    emptied <- c(emptied, basename(f))
    message(sprintf("[refresh] now empty upstream, previous body retained: %s", e$url))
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

max_emptied <- suppressWarnings(as.integer(Sys.getenv("EAG_SNAPSHOT_MAX_EMPTIED", "10")))
if (is.na(max_emptied) || max_emptied < 0L) max_emptied <- 10L
emptied_ok <- length(emptied) <= max_emptied

log_line <- sprintf("%s refreshed %d/%d; fetch failures=%d; corrupt=%d; emptied upstream (previous kept)=%d; coverage=%s",
                    format(Sys.time(), tz = "UTC", usetz = TRUE), ok, length(files),
                    failed, corrupt, length(emptied), if (coverage_ok) "ok" else "failed")
.atomic_replace(file.path(SNAP_DIR, "refresh.log"),
                function(tmp) writeLines(log_line, tmp, useBytes = TRUE))

if (failed == 0L && corrupt == 0L && coverage_ok && emptied_ok) {
  .write_json_atomic(list(schema = 1L, end_period = default_end_period(),
                          contract_id = .snapshot_contract_id(),
                          count = length(files_after),
                          queries = sort(basename(files_after)),
                          retained_previous = as.list(sort(emptied))), SNAP_MANIFEST_FILE)
  mark_snapshot_success()
  if (length(emptied)) {
    write_snapshot_health("degraded", sprintf(
      "Refreshed %d entries; %d now empty upstream kept their previous data", ok, length(emptied)),
      length(emptied))
  } else {
    write_snapshot_health("ready", sprintf("Refreshed and validated %d entries", ok))
  }
  cat(sprintf("refreshed %d/%d; %d retained from previous data; validation clean\n",
              ok, length(files), length(emptied)))
  quit(status = 0)
}

msg <- sprintf(paste("Refresh incomplete: %d fetch failures, %d corrupt entries,",
                     "%d entries empty upstream (limit %d); previous data retained"),
               failed, corrupt, length(emptied), max_emptied)
write_snapshot_health(if (coverage_ok) "degraded" else "unhealthy", msg, failed + corrupt + length(emptied))
cat(msg, "\n")
quit(status = 1)
