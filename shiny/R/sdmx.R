# R/sdmx.R — SDMX data pipeline: key building, fetch + CSV parse + cache, shaping.
# Port of js/sdmx.js. Server-side R fetches the OECD API directly with a browser-ish
# User-Agent (curl-style requests pass Cloudflare's bot management far more easily than
# cross-origin browser fetches, so no proxy is needed here). Successful responses are
# cached on disk (7 days) so revisits and shared sessions are free.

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
  parts <- vapply(dims, function(d) {
    v <- filters[[d]]
    if (is.null(v)) v <- DIM_DEFAULTS[[d]]
    if (!is.null(v)) {
      codes <- if (d == "REF_AREA") unlist(f$areas) else names(f$codes[[d]])
      dropped <- setdiff(v, codes)
      if (length(dropped)) {
        # A dropped code silently becomes a wildcard — that once turned a pinned
        # EDUCATION_LEV into mixed sub-level rows (enrol_counts has no 5T8 aggregate).
        warning(sprintf("[sdmx] %s: %s code(s) not in the flow's constraints: %s — dim %s",
                        flow_key, d, paste(dropped, collapse = ","),
                        if (length(v) > length(dropped)) "partially filtered" else "left as WILDCARD"),
                call. = FALSE)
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
# Freshness comes from the refresh cycle (tools/refresh_snapshot.R, spawned daily by
# global.R), which re-fetches every entry in place. A cache miss (a query the snapshot
# has never seen) falls through to a live fetch and is added to the snapshot.
SNAP_DIR <- file.path(APP_DIR, "data", "snapshot")
dir.create(SNAP_DIR, showWarnings = FALSE, recursive = TRUE)
.snap_path <- function(url) file.path(SNAP_DIR, paste0("q_", substr(rlang::hash(url), 1, 24), ".rds"))

# In-memory memo (1 h) so repeated panel loads skip the disk read, while still picking
# up files rewritten by the daily refresh process within the hour.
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
  body <- .fetch_csv_network(url)              # snapshot miss → live fetch (errors reach the panel)
  saveRDS(list(url = url, t = as.numeric(Sys.time()), body = body), p)
  .memo[[url]] <- list(t = as.numeric(Sys.time()), body = body)
  body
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
      if (attempt == max_try) stop("OECD API rate limit (HTTP 429) — wait a minute and retry")
      ra <- suppressWarnings(as.numeric(httr2::resp_header(resp, "Retry-After")))
      Sys.sleep(if (!is.na(ra)) ra else if (attempt == 1) 3 else 12); next
    }
    if (st >= 400) stop(sprintf("OECD API error %d", st))
    return(httr2::resp_body_string(resp))
  }
}

# ── query provenance collector ──
# While a chart renders, renderChart() (R/ui_helpers.R) opens a collector; every
# fetch_data() call then records what it fetched (flow, filters, years, data flags).
# The result powers each panel's "About this data" modal and raw-CSV download.
.qcollect <- new.env(parent = emptyenv())
.qcollect$active <- NULL

.describe_query <- function(flow_key, f, filters, start, end, url, rows) {
  flags <- character(0)
  if ("OBS_STATUS_LABEL" %in% names(rows)) {
    lab <- rows$OBS_STATUS_LABEL
    tab <- table(lab[nzchar(lab) & !(lab %in% c("Normal value", "Normal"))])
    if (length(tab)) flags <- sprintf("%s (%s obs.)", names(tab), as.integer(tab))
  }
  yrs <- if (nrow(rows) && "TIME_PERIOD" %in% names(rows)) range(rows$TIME_PERIOD) else NULL
  list(flow = flow_key, name = f$name, id = f$id, version = f$version,
       filters = filters, start = start, end = end, url = url,
       nrow = nrow(rows), years = yrs, flags = flags)
}

# fetch_data(flow_key, filters, start, end) -> data.frame of rows.
# Columns are the CSV headers (REF_AREA, TIME_PERIOD, OBS_VALUE, plus <DIM>_LABEL).
fetch_data <- function(flow_key, filters = list(), start = "2010", end = "2025") {
  f <- flow_meta(flow_key)
  key <- build_key(flow_key, filters)
  path <- sprintf("data/%s,%s,%s/%s?format=csvfilewithlabels&startPeriod=%s&endPeriod=%s",
                  AGENCY, f$id, f$version, key, start, end)
  url <- paste0(SDMX_BASE, "/", path)
  message(sprintf("[sdmx] %s %s", flow_key, url))
  body <- .fetch_csv(url)
  rows <- parse_csv(body)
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
  v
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
