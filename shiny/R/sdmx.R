# R/sdmx.R — SDMX data pipeline: key building, fetch + CSV parse + cache, shaping.
# Port of js/sdmx.js. Server-side R fetches the OECD API directly with a browser-ish
# User-Agent (curl-style requests pass Cloudflare's bot management far more easily than
# cross-origin browser fetches, so no proxy is needed here). Successful responses are
# served from a durable weekly snapshot so revisits and shared sessions are free.

# Dims that get a default when present in a flow and not specified by the caller.
DIM_DEFAULTS <- list(STATISTICAL_OPERATION = "OBS")

flow_meta <- function(flow_key) {
  f <- FLOWS[[flow_key]]
  if (is.null(f)) stop(sprintf("Unknown flow key: %s", flow_key))
  f
}

# Build the dotted SDMX key from a filters list list(DIM = code | c(codes)).
# Unspecified dims: auto-pin if the flow only ever uses one code, else wildcard.
build_key <- function(flow_key, filters = list()) {
  f <- flow_meta(flow_key)
  dims <- unlist(f$dims)
  unknown <- setdiff(names(filters), dims)
  if (length(unknown)) stop("Unknown dimensions in ", flow_key, ": ", paste(unknown, collapse = ", "))
  parts <- vapply(dims, function(d) {
    v <- filters[[d]]
    if (is.null(v)) v <- DIM_DEFAULTS[[d]]
    if (!is.null(v)) {
      codes <- if (d == "REF_AREA") unlist(f$areas) else names(f$codes[[d]])
      dropped <- setdiff(v, codes)
      if (length(dropped)) {
        # A dropped code silently becomes a wildcard — that once turned a pinned
        # EDUCATION_LEV into mixed sub-level rows (enrol_counts has no 5T8 aggregate).
        stop(sprintf("[sdmx] %s: %s code(s) not in the flow's constraints: %s",
                     flow_key, d, paste(dropped, collapse = ",")), call. = FALSE)
      }
      if (length(v) > 1) return(paste(v[v %in% codes], collapse = "+"))
      return(if (v %in% codes) v else "")
    }
    if (d != "REF_AREA") {
      codes <- names(f$codes[[d]])
      if (length(codes) == 1) return(codes[[1]])
    }
    ""
  }, character(1))
  paste(parts, collapse = ".")
}

# ── snapshot store ──
# The app is offline-first: every SDMX response lives as an .rds under data/snapshot/
# (list(url, t, body)). A file on disk is ALWAYS served — regardless of age — so pages
# render instantly and never depend on the OECD API being reachable or willing.
# Freshness comes from the separate snapshot worker (tools/snapshot_job.R), which
# re-fetches entries without occupying the Shiny process. Development cache misses can
# fall through to a live fetch; production uses EAG_SNAPSHOT_READ_ONLY=true.
SNAP_DIR <- if (exists("active_generation")) active_generation() else file.path(APP_DIR, "data", "snapshot")
SNAP_ROOT <- file.path(APP_DIR, "data", "snapshot")
dir.create(SNAP_DIR, showWarnings = FALSE, recursive = TRUE)
.snap_path <- function(url) file.path(SNAP_DIR, paste0("q_", substr(rlang::hash(url), 1, 24), ".rds"))
SNAP_HEALTH_DIR <- file.path(SNAP_ROOT, "healthz")
dir.create(SNAP_HEALTH_DIR, showWarnings = FALSE, recursive = TRUE)
SNAP_HEALTH_FILE <- file.path(SNAP_HEALTH_DIR, "health.json")
SNAP_MANIFEST_FILE <- file.path(SNAP_DIR, "manifest.json")
SNAP_SUCCESS_FILE <- file.path(SNAP_DIR, ".last_success")
SNAP_LOCK_DIR <- file.path(SNAP_ROOT, ".worker.lock")

.env_true <- function(name, default = FALSE) {
  raw <- Sys.getenv(name, if (default) "true" else "false")
  tolower(trimws(raw)) %in% c("1", "true", "yes", "on")
}

# Save to a complete temporary file and replace the destination only after it can be
# read back. POSIX rename is atomic; the backup branch keeps Windows development runs
# recoverable where rename-over-existing is not supported.
.atomic_replace <- function(path, write_tmp, verify_tmp = NULL) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  tmp <- tempfile(paste0(basename(path), "."), tmpdir = dirname(path))
  on.exit(unlink(tmp, force = TRUE), add = TRUE)
  write_tmp(tmp)
  if (!is.null(verify_tmp)) verify_tmp(tmp)
  if (file.rename(tmp, path)) return(invisible(path))
  bak <- paste0(path, ".bak")
  unlink(bak, force = TRUE)
  had_old <- file.exists(path)
  if (had_old && !file.rename(path, bak)) stop("Could not protect existing file: ", path)
  ok <- file.rename(tmp, path)
  if (!ok && had_old) file.rename(bak, path)
  if (!ok) stop("Could not replace file atomically: ", path)
  unlink(bak, force = TRUE)
  invisible(path)
}

.write_rds_atomic <- function(object, path) {
  .atomic_replace(path,
    function(tmp) saveRDS(object, tmp),
    function(tmp) invisible(readRDS(tmp)))
}

.write_json_atomic <- function(object, path, pretty = TRUE) {
  .atomic_replace(path,
    function(tmp) writeLines(jsonlite::toJSON(object, auto_unbox = TRUE, null = "null",
                                               pretty = pretty), tmp, useBytes = TRUE),
    function(tmp) invisible(jsonlite::fromJSON(tmp, simplifyVector = FALSE)))
}

.snapshot_files <- function() list.files(SNAP_DIR, pattern = "^q_.*\\.rds$", full.names = TRUE)
.snapshot_manifest_seen <- new.env(parent = emptyenv())
.snapshot_contract_id <- function() {
  paths <- sort(c(list.files(file.path(APP_DIR, "R", "pages"), pattern = "\\.R$", full.names = TRUE),
                  file.path(APP_DIR, "R", "sdmx.R"), file.path(APP_DIR, "R", "catalog_runtime.R")))
  rlang::hash(list(files = lapply(paths, function(p) readLines(p, warn = FALSE, encoding = "UTF-8")), catalog = CATALOG))
}
.snapshot_rollover_index <- NULL

# At a calendar-year rollover the SDMX query body normally remains unchanged; only
# endPeriod advances. A full builder may clone the most recent matching body to the
# new key and let the weekly refresher replace it from the API. Normal app requests do
# not use this path, and filter/start-period changes never match.
.snapshot_period_key <- function(url)
  sub("([?&])endPeriod=[^&]*", "\\1endPeriod=*", url)

.snapshot_rollover_entry <- function(url) {
  if (!isTRUE(getOption("eag.allow_period_rollover"))) return(NULL)
  if (is.null(.snapshot_rollover_index)) {
    idx <- new.env(parent = emptyenv())
    for (f in .snapshot_files()) {
      e <- tryCatch(readRDS(f), error = function(err) NULL)
      if (is.null(e) || !is.character(e$url) || length(e$url) != 1 ||
          !is.character(e$body)) next
      key <- .snapshot_period_key(e$url)
      prior <- idx[[key]]
      if (is.null(prior) || is.null(prior$t) || e$t > prior$t) idx[[key]] <- e
    }
    .snapshot_rollover_index <<- idx
  }
  candidate <- .snapshot_rollover_index[[.snapshot_period_key(url)]]
  if (is.null(candidate) || identical(candidate$url, url)) NULL else candidate
}

snapshot_lock_acquire <- function() {
  ok <- dir.create(SNAP_LOCK_DIR, showWarnings = FALSE)
  if (ok) writeLines(sprintf("pid=%s started=%s", Sys.getpid(), format(Sys.time(), tz = "UTC", usetz = TRUE)),
                     file.path(SNAP_LOCK_DIR, "owner"), useBytes = TRUE)
  ok
}

snapshot_lock_release <- function() {
  if (dir.exists(SNAP_LOCK_DIR)) unlink(SNAP_LOCK_DIR, recursive = TRUE, force = TRUE)
  invisible()
}

snapshot_status <- function(state = NULL, message = NULL, failures = NULL, validate = TRUE) {
  if (exists("sync_snapshot_generation")) sync_snapshot_generation()
  manifest <- if (file.exists(SNAP_MANIFEST_FILE))
    tryCatch(jsonlite::fromJSON(SNAP_MANIFEST_FILE, simplifyVector = FALSE), error = function(e) NULL) else NULL
  expected <- suppressWarnings(as.integer(if (is.null(manifest$count)) NA_integer_ else manifest$count))
  all_files <- .snapshot_files()
  names_expected <- if (is.null(manifest$queries)) character(0) else unlist(manifest$queries)
  files <- if (length(names_expected)) file.path(SNAP_DIR, names_expected) else all_files
  readable <- vapply(files, function(f) file.exists(f) &&
                       (!validate || !is.null(tryCatch(readRDS(f), error = function(e) NULL))), logical(1))
  success <- if (file.exists(SNAP_SUCCESS_FILE)) format(file.mtime(SNAP_SUCCESS_FILE), tz = "UTC", usetz = TRUE) else NULL
  success_age_h <- if (file.exists(SNAP_SUCCESS_FILE))
    as.numeric(difftime(Sys.time(), file.mtime(SNAP_SUCCESS_FILE), units = "hours")) else Inf
  period_current <- !is.null(manifest$end_period) &&
    identical(as.character(manifest$end_period), default_end_period())
  contract_current <- !is.null(manifest$contract_id) &&
    identical(manifest$contract_id, .snapshot_contract_id())
  inferred <- if (is.null(manifest) || !length(files)) "initializing" else
    if (!all(readable)) "unhealthy" else
    if (!period_current || !contract_current || (!is.na(expected) && length(files) < expected)) "degraded" else
    if (!is.finite(success_age_h) || success_age_h > 8 * 24) "stale" else "ready"
  list(status = if (is.null(state)) inferred else state, entries = length(files),
       readable = sum(readable), expected = if (is.na(expected)) NULL else expected,
       orphaned = max(0L, length(all_files) - length(files)),
       last_success = success,
       contract_current = contract_current,
       success_age_hours = if (is.finite(success_age_h)) round(success_age_h, 1) else NULL,
       message = message,
       failures = if (is.null(failures)) 0L else failures)
}

write_snapshot_health <- function(state = NULL, message = NULL, failures = NULL) {
  # health.json describes the generation readers are served. Build/refresh scripts run
  # by snapshot_job.R work on an unpublished staging generation, so they must not
  # overwrite it; the job reports their outcome once it publishes or gives up.
  if (.env_true("EAG_SNAPSHOT_STAGING")) {
    if (!is.null(message)) message("[health, staging] ", if (!is.null(state)) paste0(state, ": "), message)
    return(invisible(NULL))
  }
  h <- snapshot_status(state, message, failures)
  .write_json_atomic(h, SNAP_HEALTH_FILE)
  invisible(h)
}

mark_snapshot_success <- function() {
  .atomic_replace(SNAP_SUCCESS_FILE,
    function(tmp) writeLines(format(Sys.time(), tz = "UTC", usetz = TRUE), tmp, useBytes = TRUE))
  invisible(SNAP_SUCCESS_FILE)
}

# In-memory memo (1 h) so repeated panel loads skip the disk read, while still picking
# up files rewritten by the weekly refresh process within the hour.
.memo <- new.env(parent = emptyenv())

# Minimum gap between network request starts — bursts are what trip the OECD rate
# limiter. Batch jobs (snapshot build/refresh) set options(eag.pace = 2) or slower.
.last_req <- 0
.pace <- function(gap = getOption("eag.pace", 0.35)) {
  wait <- .last_req + gap - as.numeric(Sys.time())
  if (wait > 0) Sys.sleep(wait)
  .last_req <<- as.numeric(Sys.time())
}

# Low-level fetch of one CSV url. Returns character(1) body ("" for 404 = no data).
.fetch_csv <- function(url) {
  if (isTRUE(getOption("eag.test_fixtures")) || .env_true("EAG_TEST_FIXTURES"))
    return(.snapshot_fixture_csv(url))
  m <- .memo[[url]]
  if (!is.null(m) && as.numeric(Sys.time()) - m$t < 3600) return(m$body)
  p <- .snap_path(url)
  if (file.exists(p)) {
    e <- tryCatch(readRDS(p), error = function(err) NULL)
    if (!is.null(e)) {
      .memo[[url]] <- list(t = as.numeric(Sys.time()), body = e$body)
      return(e$body)
    }
  }
  rollover <- .snapshot_rollover_entry(url)
  if (!is.null(rollover)) {
    entry <- list(url = url, t = rollover$t, body = rollover$body)
    .write_rds_atomic(entry, p)
    .memo[[url]] <- list(t = entry$t, body = entry$body)
    message("[snapshot] reused the prior period while the weekly worker refreshes it")
    return(entry$body)
  }
  if (.env_true("EAG_SNAPSHOT_READ_ONLY"))
    stop("This view is not yet available in the data snapshot; the refresh worker will add it shortly")
  body <- .fetch_csv_network(url)              # snapshot miss → live fetch (errors reach the panel)
  .write_rds_atomic(list(url = url, t = as.numeric(Sys.time()), body = body), p)
  .memo[[url]] <- list(t = as.numeric(Sys.time()), body = body)
  body
}

# Deterministic, offline rows used only by the browser regression suite. Keeping this
# hook below the snapshot boundary exercises the real parsing, shaping, chart and export
# paths while preventing CI from depending on the OECD rate limiter.
.snapshot_fixture_csv <- function(url) {
  areas <- c("DEU", "FRA", "ESP", "ITA", "NLD", "BEL", "AUT", "CHE",
             "DNK", "SWE", "NOR", "FIN", "POL", "CZE", "SVK", "PRT",
             "IRL", "GRC", "CAN", "AUS", "JPN", "KOR", "OECD")
  years <- c("2023", "2024")
  d <- expand.grid(REF_AREA = areas, TIME_PERIOD = years,
                   stringsAsFactors = FALSE, KEEP.OUT.ATTRS = FALSE)
  base <- stats::setNames(seq(42, 64, length.out = length(areas)), areas)
  base["DEU"] <- 61; base["FRA"] <- 57; base["OECD"] <- 55
  d$OBS_VALUE <- as.character(base[d$REF_AREA] + ifelse(d$TIME_PERIOD == "2024", 1, 0))
  # A1 rejects incomplete or incoherent attainment distributions. Give its three
  # component queries distinct, realistic shares that add to exactly 100 instead of
  # reusing the generic fixture value for every component (which made the E2E chart
  # correctly render as empty, leaving no tooltip or CSV rows to test).
  if (grepl("DF_LSO_NEAC_DISTR_EA,1.0", url, fixed = TRUE)) {
    tertiary <- (base[d$REF_AREA] + ifelse(d$TIME_PERIOD == "2024", 1, 0)) * 0.6
    if (grepl("ISCED11A_0T2", url, fixed = TRUE))
      d$OBS_VALUE <- as.character(58 - tertiary)
    else if (grepl("ISCED11A_3_4", url, fixed = TRUE))
      d$OBS_VALUE <- as.character(rep(42, nrow(d)))
    else if (grepl("ISCED11A_5T8", url, fixed = TRUE))
      d$OBS_VALUE <- as.character(tertiary)
  }
  if (grepl("ISCED11_35+ISCED11_3", url, fixed = TRUE)) {
    voc <- d
    voc$EDUCATION_LEV <- "ISCED11_35"
    voc$OBS_VALUE <- as.character(as.numeric(voc$OBS_VALUE) * 0.48)
    tot <- d
    tot$EDUCATION_LEV <- "ISCED11_3"
    d <- rbind(voc, tot)
    d <- d[, c("REF_AREA", "EDUCATION_LEV", "TIME_PERIOD", "OBS_VALUE")]
  }
  con <- textConnection("out", "w", local = TRUE)
  on.exit(close(con), add = TRUE)
  utils::write.csv(d, con, row.names = FALSE, quote = TRUE, na = "")
  paste(out, collapse = "\n")
}

.fetch_csv_network <- function(url) {
  UA <- paste("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
              "(KHTML, like Gecko) Chrome/124.0 Safari/537.36")
  max_try <- 3
  for (attempt in seq_len(max_try)) {
    .pace()
    resp <- tryCatch(
      httr2::request(url) |>
        httr2::req_user_agent(UA) |>
        httr2::req_timeout(45) |>
        httr2::req_error(is_error = function(r) FALSE) |>
        httr2::req_perform(),
      error = function(e) NULL
    )
    if (is.null(resp)) {                       # network / connection error
      if (attempt == max_try) stop("OECD API unreachable — check your connection and retry")
      Sys.sleep(if (attempt == 1) 3 else 8); next
    }
    st <- httr2::resp_status(resp)
    if (st == 404) return("")                  # no data for this key
    if (st == 429) {
      ra <- suppressWarnings(as.numeric(httr2::resp_header(resp, "Retry-After")))
      # OECD sometimes returns Retry-After: 0 while still blocking requests.
      # Keep a real cooldown, including before a batch moves to its next query.
      delay <- max(90 * attempt, if (length(ra) && is.finite(ra)) min(ra, 300) else 0)
      .last_req <<- as.numeric(Sys.time()) + delay
      message(sprintf("[sdmx] HTTP 429; cooling down for %d seconds", delay))
      if (attempt == max_try) stop("OECD API rate limit (HTTP 429) — retry after the cooldown")
      next
    }
    if (st >= 400) stop(sprintf("OECD API error %d", st))
    body <- httr2::resp_body_string(resp)
    if (nzchar(body)) {
      parsed <- parse_csv(body)
      if (!all(c("REF_AREA", "OBS_VALUE", "TIME_PERIOD") %in% names(parsed)))
        stop("OECD response is not an observation CSV; previous snapshot retained")
    }
    return(body)
  }
}

# ── query provenance collector ──
# While a chart renders, renderChart() (R/ui_helpers.R) opens a collector; every
# fetch_data() call then records what it fetched (flow, filters, years, data flags).
# The result powers each panel's "About this data" modal and raw-CSV download.
.qcollect <- new.env(parent = emptyenv())
.qcollect$active <- NULL

# Keep the source snapshot intact; omit the excluded area in every displayed or
# exported geographic role, including the origins/destinations of mobile students.
dashboard_rows <- function(rows) {
  for (dim in intersect(c("REF_AREA", "ORIGIN", "DESTINATION"), names(rows)))
    rows <- rows[is.na(rows[[dim]]) | rows[[dim]] != "RUS", , drop = FALSE]
  rows
}

dashboard_csv <- function(body) {
  rows <- dashboard_rows(parse_csv(body))
  con <- textConnection("csv", "w", local = TRUE)
  utils::write.csv(rows, con, row.names = FALSE, na = "")
  close(con)
  enc2utf8(paste(csv, collapse = "\r\n"))
}

# Labels are flow-specific: a region and a community are different reporting units.
.area_flow_labels <- new.env(parent = emptyenv())
remember_area_labels <- function(flow, rows) {
  if (!all(c("REF_AREA", "REF_AREA_LABEL") %in% names(rows))) return(invisible())
  rows <- rows[!duplicated(rows$REF_AREA) & nzchar(rows$REF_AREA_LABEL), , drop = FALSE]
  .area_flow_labels[[flow]] <- stats::setNames(as.list(rows$REF_AREA_LABEL), rows$REF_AREA)
}

.describe_query <- function(flow_key, f, filters, start, end, url, rows) {
  flags <- character(0)
  if ("OBS_STATUS_LABEL" %in% names(rows)) {
    lab <- rows$OBS_STATUS_LABEL
    tab <- table(lab[nzchar(lab) & !(lab %in% c("Normal value", "Normal"))])
    if (length(tab)) flags <- sprintf("%s (%s obs.)", names(tab), as.integer(tab))
  }
  yrs <- if (nrow(rows) && "TIME_PERIOD" %in% names(rows)) range(rows$TIME_PERIOD) else NULL
  list(flow = flow_key, name = f$name, id = f$id, version = f$version,
       metadata = f, snapshot_dir = SNAP_DIR,
       filters = filters, start = start, end = end, url = url,
       nrow = nrow(rows), years = yrs, flags = flags)
}

# The API returns no later observations when a flow has not reached the current year,
# so a dynamic bound is safer than freezing the dashboard at one release year.
default_end_period <- function() format(Sys.Date(), "%Y")

sdmx_query_url <- function(flow_key, filters = list(), start = "2010",
                           end = default_end_period()) {
  f <- flow_meta(flow_key)
  key <- build_key(flow_key, filters)
  path <- sprintf("data/%s,%s,%s/%s?format=csvfilewithlabels&startPeriod=%s&endPeriod=%s",
                  AGENCY, f$id, f$version, key, start, end)
  paste0(SDMX_BASE, "/", path)
}

# fetch_data(flow_key, filters, start, end) -> data.frame of rows.
# Columns are the CSV headers (REF_AREA, TIME_PERIOD, OBS_VALUE, plus <DIM>_LABEL).
fetch_data <- function(flow_key, filters = list(), start = "2010",
                       end = default_end_period()) {
  # Bind metadata and data for this fetch, so a publication between key-building steps
  # cannot mix dimensions from different versions. Inside with_snapshot_generation()
  # (every chart/panel render) this is a no-op and the whole render shares one binding.
  if (exists("sync_snapshot_generation")) sync_snapshot_generation()
  f <- flow_meta(flow_key)
  url <- sdmx_query_url(flow_key, filters, start, end)
  if (isTRUE(getOption("eag.collect_snapshot_manifest")))
    .snapshot_manifest_seen[[basename(.snap_path(url))]] <- TRUE
  message(sprintf("[sdmx] %s %s", flow_key, url))
  body <- .fetch_csv(url)
  rows <- dashboard_rows(parse_csv(body))
  remember_area_labels(flow_key, rows)
  message(sprintf("[sdmx] %s %d rows", flow_key, nrow(rows)))
  if (!is.null(.qcollect$active)) {
    .qcollect$active[[length(.qcollect$active) + 1]] <-
      .describe_query(flow_key, f, filters, start, end, url, rows)
  }
  rows
}

# ── CSV (csvfilewithlabels: each code column followed by its label column) ──
parse_csv <- function(txt) {
  if (is.null(txt) || !nzchar(txt)) return(data.frame())
  df <- tryCatch(
    utils::read.csv(text = txt, check.names = FALSE, colClasses = "character",
                    stringsAsFactors = FALSE, na.strings = character(0)),
    error = function(e) data.frame()
  )
  if (!nrow(df)) return(df)
  h <- names(df)
  # Label columns follow a code column and are not all-caps codes: expose as <CODE>_LABEL.
  is_code <- function(x) grepl("^[A-Z0-9_]+$", x)
  for (i in seq_along(h)[-1]) {
    if (is_code(h[i - 1]) && !is_code(h[i])) h[i] <- paste0(h[i - 1], "_LABEL")
  }
  names(df) <- h
  # Some flows (e.g. teachers' salaries DSD_EAG_SAL_ACT) carry the year in REF_PERIOD
  # instead of a TIME_PERIOD dimension. Normalise so shaping helpers work uniformly.
  if (!("TIME_PERIOD" %in% names(df)) && "REF_PERIOD" %in% names(df))
    df$TIME_PERIOD <- df$REF_PERIOD
  df
}

# ── shaping helpers (mirror js/sdmx.js) ──

# Numeric OBS_VALUE column (NA where missing / non-finite).
val_col <- function(rows) {
  if (!nrow(rows) || is.null(rows$OBS_VALUE)) return(numeric(0))
  v <- suppressWarnings(as.numeric(rows$OBS_VALUE))
  v[!is.finite(v)] <- NA_real_
  # These units are bounded shares, unlike earnings indices or spending relative
  # to GDP per capita. Preserve raw OBS_VALUE for provenance/downloads.
  if ("UNIT_MEASURE" %in% names(rows)) {
    bounded <- rows$UNIT_MEASURE %in% c("PT_EXP", "PT_OTE_S13")
    v[bounded & !is.na(v) & (v < 0 | v > 100)] <- NA_real_
  }
  v
}

# Latest complete, same-year components. Never normalise published percentages:
# independently calculated aggregate means need not form a distribution.
common_latest <- function(parts, total = 100, tolerance = 0.2) {
  empty <- data.frame(code = character(), value = numeric(), year = character())
  frames <- lapply(seq_along(parts), function(i) {
    r <- parts[[i]]
    if (!nrow(r)) return(NULL)
    d <- data.frame(REF_AREA = r$REF_AREA, TIME_PERIOD = r$TIME_PERIOD,
                    value = val_col(r), stringsAsFactors = FALSE)
    if (anyDuplicated(d[c("REF_AREA", "TIME_PERIOD")]))
      stop("Distribution contains duplicate area-year observations.")
    names(d)[3] <- paste0("v", i)
    d
  })
  if (any(vapply(frames, is.null, logical(1)))) return(lapply(parts, function(x) empty))
  joined <- Reduce(function(a, b) merge(a, b, by = c("REF_AREA", "TIME_PERIOD")), frames)
  vals <- paste0("v", seq_along(parts))
  joined <- joined[complete.cases(joined[, vals, drop = FALSE]), , drop = FALSE]
  # Keep each area's latest year whose components form a valid distribution, so one
  # inconsistent new release year does not remove the area from the chart.
  valid <- rowSums(joined[, vals, drop = FALSE] < 0 | joined[, vals, drop = FALSE] > 100) == 0
  sums <- rowSums(joined[, vals, drop = FALSE])
  valid <- valid & if (is.null(total)) sums <= 100 + tolerance else abs(sums - total) <= tolerance
  joined <- joined[valid, , drop = FALSE]
  joined <- joined[order(joined$REF_AREA, joined$TIME_PERIOD), , drop = FALSE]
  joined <- joined[!duplicated(joined$REF_AREA, fromLast = TRUE), , drop = FALSE]
  lapply(vals, function(v) data.frame(code = joined$REF_AREA, value = joined[[v]],
                                     year = joined$TIME_PERIOD, stringsAsFactors = FALSE))
}

# One reference year per area for a category comparison; do not backfill missing
# categories with older observations and present them as one distribution.
latest_area_rows <- function(rows) {
  if (!nrow(rows)) return(rows)
  reported <- rows[is.finite(val_col(rows)), , drop = FALSE]
  if (!nrow(reported)) return(rows[FALSE, , drop = FALSE])
  years <- vapply(split(as.character(reported$TIME_PERIOD), reported$REF_AREA), max, character(1))
  keep <- rows$TIME_PERIOD == years[rows$REF_AREA]
  rows[!is.na(keep) & keep, , drop = FALSE]
}

# One reference year per area for a category comparison (fields, subjects): the year
# with the most reported categories, the latest on ties. Avoids showing an average for
# only the few categories already published for a new year, without mixing years.
best_area_rows <- function(rows, cat_col) {
  if (!nrow(rows)) return(rows)
  reported <- rows[is.finite(val_col(rows)), , drop = FALSE]
  if (!nrow(reported)) return(rows[FALSE, , drop = FALSE])
  counts <- stats::aggregate(list(n = reported[[cat_col]]),
    by = list(REF_AREA = reported$REF_AREA, TIME_PERIOD = as.character(reported$TIME_PERIOD)),
    FUN = function(x) length(unique(x)))
  counts <- counts[order(counts$REF_AREA, -counts$n, -as.numeric(counts$TIME_PERIOD)), ]
  best <- counts[!duplicated(counts$REF_AREA), ]
  years <- stats::setNames(best$TIME_PERIOD, best$REF_AREA)
  keep <- as.character(rows$TIME_PERIOD) == years[rows$REF_AREA]
  rows[!is.na(keep) & keep, , drop = FALSE]
}

# Most recent row per REF_AREA -> data.frame(code, value, year, + all original cols).
latest_by_area <- function(rows) {
  if (!nrow(rows)) return(data.frame(code = character(0), value = numeric(0),
                                     year = character(0), stringsAsFactors = FALSE))
  rows$.val <- val_col(rows)
  rows <- rows[!is.na(rows$.val), , drop = FALSE]
  if (!nrow(rows)) return(data.frame(code = character(0), value = numeric(0),
                                     year = character(0), stringsAsFactors = FALSE))
  ord <- order(rows$REF_AREA, rows$TIME_PERIOD)
  rows <- rows[ord, , drop = FALSE]
  keep <- !duplicated(rows$REF_AREA, fromLast = TRUE)   # last = highest year per area
  out <- rows[keep, , drop = FALSE]
  out$code  <- out$REF_AREA
  out$value <- out$.val
  out$year  <- out$TIME_PERIOD
  out$.val  <- NULL
  rownames(out) <- out$code
  out
}

# Look up a single area's latest value / year from a latest_by_area() frame.
lba_value <- function(latest, code) {
  if (is.null(code) || !nrow(latest)) return(NA_real_)
  i <- match(code, latest$code); if (is.na(i)) NA_real_ else latest$value[i]
}
lba_year <- function(latest, code) {
  if (is.null(code) || !nrow(latest)) return(NA_character_)
  i <- match(code, latest$code); if (is.na(i)) NA_character_ else latest$year[i]
}
# Values aligned to a vector of codes (NA where an area is missing) — mirrors
# codes.map(c => val(m.get(c))).
lba_pick <- function(latest, codes) {
  vapply(codes, function(c) lba_value(latest, c), numeric(1))
}

# Reference years aligned to a vector of codes ("" where missing) — feeds the
# per-series `years` that grouped/stacked chart tooltips display.
lba_years <- function(latest, codes) {
  vapply(codes, function(c) {
    y <- lba_year(latest, c); if (is.na(y)) "" else y
  }, character(1))
}

# Time series for one area: list(years, values), year-sorted.
by_year <- function(rows, area) {
  if (!nrow(rows)) return(list(years = character(0), values = numeric(0)))
  rows$.val <- val_col(rows)
  sub <- rows[rows$REF_AREA == area & !is.na(rows$.val), , drop = FALSE]
  if (!nrow(sub)) return(list(years = character(0), values = numeric(0)))
  sub <- sub[order(sub$TIME_PERIOD), , drop = FALSE]
  list(years = sub$TIME_PERIOD, values = sub$.val)
}

uniq <- function(rows, col) {
  if (!nrow(rows) || is.null(rows[[col]])) return(character(0))
  u <- unique(rows[[col]]); u[nzchar(u)]
}
