# Build (or top up) the data snapshot: execute every page's server function through
# every toggle combination so each fetch_data() call fires once and lands in
# data/snapshot/. All queries are country-independent, so one build serves every
# highlight/compare country. Idempotent — already-snapshotted queries are skipped.
#
#   Rscript tools/build_snapshot.R          (run from the shiny/ app dir; ~10-20 min cold)
#
# Paced at ~2 s per network request — the OECD limiter blocks bursts hard.
options(eag.pace = 2.2, eag.no_refresh = TRUE, eag.collect_snapshot_manifest = TRUE,
        eag.allow_period_rollover = TRUE)
setwd(normalizePath(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(FALSE), value = TRUE)[1])), "..")))
source("global.R")
write_snapshot_health("building", "Building or extending the snapshot")

n_before <- length(list.files(SNAP_DIR, pattern = "^q_.*\\.rds$"))
cat(sprintf("Snapshot entries before: %d\n", n_before))

# Toggle map from a page's rendered UI: every pbtn carries data-input / data-value.
toggles_of <- function(html) {
  m <- gregexpr('data-input="([^"]+)" data-value="([^"]+)"', html)[[1]]
  if (m[1] == -1) return(list())
  pairs <- regmatches(html, gregexpr('data-input="[^"]+" data-value="[^"]+"', html))[[1]]
  ids  <- sub('.*data-input="([^"]+)".*', "\\1", pairs)
  vals <- sub('.*data-value="([^"]+)".*', "\\1", pairs)
  split(vals, ids)
}

# Output ids from the rendered UI: echarts charts (ch_*) and the profile's HTML grid.
outputs_of <- function(html) {
  ids <- unique(unlist(regmatches(html, gregexpr('id="(ch_[a-z0-9_]+|pf_grid)"', html))))
  sub('^id="', "", sub('"$', "", ids))
}

errors <- character(0)
max_combinations <- suppressWarnings(as.integer(Sys.getenv("EAG_SNAPSHOT_MAX_COMBINATIONS", "512")))
if (is.na(max_combinations) || max_combinations < 1L) max_combinations <- 512L
for (pid in names(PAGES)) {
  pg <- PAGES[[pid]]
  # Profile rendering intentionally tolerates unavailable indicators. The builder
  # must not: execute its full contract outside that UI error-catching boundary.
  if (is.function(pg$snapshot_fetch)) {
    tryCatch(pg$snapshot_fetch(), error = function(e) {
      errors <<- c(errors, sprintf("%s snapshot contract: %s", pid, conditionMessage(e)))
    })
  }
  html <- as.character(pg$ui())
  # Each chart has its own buttons, so combinations are enumerated panel by panel
  # (panel_units, R/ui_helpers.R) rather than across every toggle on the page.
  units <- panel_units(html, 'id="(ch_[a-z0-9_]+|pf_grid)"')
  if (!length(units)) next
  units <- lapply(units, function(u) {
    u$combos <- if (length(u$toggles)) expand.grid(u$toggles, stringsAsFactors = FALSE) else data.frame(row.names = 1)
    if (nrow(u$combos) > max_combinations)
      stop(sprintf("%s (%s) expands to %d toggle combinations (limit %d); declare its snapshot queries explicitly instead of silently truncating them",
                   pid, paste(u$outputs, collapse = ", "), nrow(u$combos), max_combinations))
    u
  })
  cat(sprintf("%-9s %d output(s) x %d combo(s)\n", pid, sum(lengths(lapply(units, `[[`, "outputs"))),
              sum(vapply(units, function(u) nrow(u$combos), integer(1)))))
  # testServer(args=) only supports modules; wrap the page server so `rv` is closed over.
  rv <- reactiveValues(country = "DEU", country2 = "FRA")
  wrapper <- local({
    srv <- pg$server; rv_ <- rv
    function(input, output, session) srv(input, output, session, rv_)
  })
  shiny::testServer(wrapper, {
    for (u in units) for (ci in seq_len(nrow(u$combos))) {
      if (ncol(u$combos)) do.call(session$setInputs, as.list(u$combos[ci, , drop = FALSE]))
      for (o in u$outputs) {
        tryCatch(invisible(output[[o]]),
          error = function(e) {
            msg <- conditionMessage(e)
            if (!grepl("No (data|.*data)", msg))    # expected "no data" validations are fine
              errors <<- c(errors, sprintf("%s/%s [combo %d]: %s", pid, o, ci, msg))
          })
      }
    }
  })
}

n_after <- length(list.files(SNAP_DIR, pattern = "^q_.*\\.rds$"))
sz <- sum(file.info(list.files(SNAP_DIR, pattern = "\\.rds$", full.names = TRUE))$size)
cat(sprintf("\nSnapshot entries after: %d (+%d), %.1f MB\n", n_after, n_after - n_before, sz / 1024^2))
if (length(errors)) {
  cat("Output errors (rerun the builder to retry failed fetches):\n")
  for (e in unique(errors)) cat("  -", e, "\n")
  write_snapshot_health("degraded", sprintf("Build encountered %d output errors", length(unique(errors))),
                        length(unique(errors)))
  quit(status = 1)
}

query_names <- sort(ls(.snapshot_manifest_seen, all.names = TRUE))
files <- file.path(SNAP_DIR, query_names)
entries <- lapply(files, function(f) tryCatch(readRDS(f), error = function(e) NULL))
readable <- vapply(entries, function(e) !is.null(e) && is.character(e$url) &&
                     length(e$url) == 1 && is.character(e$body), logical(1))
min_entries <- suppressWarnings(as.integer(Sys.getenv("EAG_SNAPSHOT_MIN_ENTRIES", "250")))
if (is.na(min_entries)) min_entries <- 250L
if (length(files) < min_entries || !all(readable)) {
  msg <- sprintf("Snapshot validation failed: %d entries (%d required), %d unreadable",
                 length(files), min_entries, sum(!readable))
  write_snapshot_health("unhealthy", msg, sum(!readable))
  stop(msg)
}

manifest <- list(schema = 1L, end_period = default_end_period(),
                 contract_id = .snapshot_contract_id(),
                 count = length(files), queries = query_names)
.write_json_atomic(manifest, SNAP_MANIFEST_FILE)
orphan_files <- setdiff(.snapshot_files(), files)
if (length(orphan_files)) {
  unlink(orphan_files, force = TRUE)
  cat(sprintf("Pruned %d obsolete snapshot entries\n", length(orphan_files)))
}
# A top-up verifies coverage, not freshness of previously cached responses.
ages <- vapply(entries, function(e) if (length(e$t) == 1) (as.numeric(Sys.time()) - as.numeric(e$t)) / 3600 else Inf, numeric(1))
if (all(is.finite(ages) & ages <= 36)) mark_snapshot_success()
write_snapshot_health(message = sprintf("Validated %d snapshot entries", length(files)))
cat("BUILD CLEAN\n")
