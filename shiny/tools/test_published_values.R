# Chart-boundary audit: every plotted number must be an unmodified source value.
# Deliberately irregular fixture values make sums, ratios and complements detectable.
options(eag.no_refresh = TRUE, eag.test_fixtures = TRUE)
source("global.R")
seen <- new.env(parent = emptyenv())
allowed <- numeric()
original_fetch <- fetch_data
fetch_data <- function(flow_key, filters = list(), start = "2010", end = default_end_period()) {
  stopifnot(is.null(filters$REF_AREA))
  build_key(flow_key, filters)
  rows <- original_fetch(flow_key, filters, start, end)
  allowed <<- unique(c(allowed, suppressWarnings(as.numeric(rows$OBS_VALUE))))
  seen[[sdmx_query_url(flow_key, filters, start, end)]] <- list(flow = flow_key, filters = filters)
  rows
}
original_fixture <- .snapshot_fixture_csv
.snapshot_fixture_csv <- function(url) {
  rows <- parse_csv(original_fixture(url))
  flow <- Filter(function(f) grepl(paste0(",", f$id, ","), url, fixed = TRUE), FLOWS)[[1]]
  key <- sub("[?].*", "", sub(".*?/data/[^/]+/", "", url))
  parts <- strsplit(paste0(key, ".END"), ".", fixed = TRUE)[[1]]
  selections <- lapply(seq_along(flow$dims), function(i) {
    dim <- flow$dims[[i]]
    if (dim == "REF_AREA") return(unique(rows$REF_AREA))
    if (nzchar(parts[i])) return(strsplit(parts[i], "+", fixed = TRUE)[[1]])
    codes <- names(flow$codes[[dim]])
    if (dim == "ORIGIN") return(c("DEU", "FRA", "ITA"))
    if (dim == "SUBJ_TYPE") return(c("READ", "MATH", "FXTM"))
    head(codes, 2)
  })
  names(selections) <- unlist(flow$dims)
  selections$TIME_PERIOD <- c("2023", "2024")
  rows <- expand.grid(selections, stringsAsFactors = FALSE, KEEP.OUT.ATTRS = FALSE)
  # Distinct small shares; tests selection, missingness and preservation, not totals.
  seed <- strtoi(substr(rlang::hash(url), 1, 6), 16L)
  rows$OBS_VALUE <- withr::with_seed(seed, runif(nrow(rows), 0.01, 99.9))
  con <- textConnection("body", "w", local = TRUE)
  write.csv(rows, con, row.names = FALSE); close(con)
  paste(body, collapse = "\n")
}
check_values <- function(values) {
  values <- as.numeric(values)
  if (any(is.finite(values) & !values %in% allowed))
    stop("Chart contains values not present in published source observations")
}
# Inspect chart inputs directly; chart factory rendering has its own regression suite.
renderChart <- function(expr) {
  q <- substitute(expr); penv <- parent.frame()
  renderText({eval(q, penv); "values checked"})
}
barH <- function(items, ...) {check_values(items$value); htmlwidgets::createWidget("audit", list())}
groupedH <- function(labels, series, ...) {
  for (s in series) check_values(s$data)
  htmlwidgets::createWidget("audit", list())
}
stackedH <- function(labels, series, ...) {
  for (s in series) check_values(s$data)
  htmlwidgets::createWidget("audit", list())
}
lineChart <- function(years, series, ...) {
  for (s in series) check_values(s$data)
  htmlwidgets::createWidget("audit", list())
}
dotH <- function(labels, series, ...) {
  for (s in series) check_values(s$data)
  htmlwidgets::createWidget("audit", list())
}
for (pid in names(PAGES)) {
  pg <- PAGES[[pid]]
  if (!is.function(pg$server)) next
  # Each chart has its own buttons: enumerate toggle combinations panel by panel.
  units <- panel_units(as.character(pg$ui()))
  rv <- reactiveValues(country = "DEU", country2 = "FRA")
  wrapper <- local({srv <- pg$server; function(input, output, session) srv(input, output, session, rv)})
  n <- sum(vapply(units, function(u) if (length(u$toggles)) nrow(expand.grid(u$toggles)) else 1L, integer(1)))
  shiny::testServer(wrapper, {
    for (u in units) {
      combos <- if (length(u$toggles)) expand.grid(u$toggles, stringsAsFactors = FALSE) else data.frame(row.names = 1)
      for (i in seq_len(nrow(combos))) {
        if (ncol(combos)) do.call(session$setInputs, as.list(combos[i, , drop = FALSE]))
        for (id in u$outputs) tryCatch(invisible(output[[id]]), error = function(e) {
          if (!grepl("No .*data|No data|No reported", conditionMessage(e))) stop(e)
        })
      }
    }
  })
  cat(pid, n, "combinations checked\n")
}
# A profile contains published numbers and dates, never computed scores or ranks.
env <- environment(PAGES$profile$server)
ind <- get("INDICATORS", env)[[1]]
a <- get("analyse", env)(data.frame(REF_AREA = c("DEU", "FRA"),
  TIME_PERIOD = "2024", OBS_VALUE = c(31.7, 48.2)), ind, "DEU", "FRA")
stopifnot(identical(a$v, 31.7), is.na(a$oecd), is.null(a$rank), is.null(a$mean), is.null(a$z))
jsonlite::write_json(lapply(ls(seen), function(url) c(list(url = url), seen[[url]])),
  "query-audit.json", pretty = TRUE, auto_unbox = TRUE)
cat("PUBLISHED VALUE AUDIT OK:", length(ls(seen)), "unique country-independent queries\n")
