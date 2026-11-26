# Base-R regression checks for changes.md. No network or optional packages needed.
# Load the actual pure helpers without booting the Shiny application.
setwd(normalizePath(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(FALSE), value = TRUE)[1])), "..")))
load_functions <- function(path, wanted) {
  for (expr in parse(path, encoding = "UTF-8")) {
    if (is.call(expr) && identical(expr[[1]], as.name("<-")) && is.symbol(expr[[2]]) &&
        as.character(expr[[2]]) %in% wanted) eval(expr, envir = .GlobalEnv)
  }
}
load_functions("R/charts.R", c("fmt", "sort_items", "bar_color", "area_label", "SUBNAT_PARENT", "highlight_codes"))
load_functions("R/sdmx.R", c("parse_csv", "dashboard_rows", "dashboard_csv", "remember_area_labels",
  "val_col", "common_latest", "latest_by_area", "lba_value", "lba_year", "lba_pick", "lba_years"))
load_functions("R/ui_helpers.R", c("is_country", "territorial_notices", "data_explorer_url"))
load_functions("tools/snapshot_daemon.R", "snapshot_wait_seconds")
`%||%` <- function(a, b) if (is.null(a) || !length(a)) b else a
AVG_CODES <- c("OECD", "EU25", "EU22", "G20")
SUBNAT_CODES <- c("BEFL", "BEFR", "BFL", "BFR", "UKB", "UKM")
HL_COLOR <- "orange"; CMP_COLOR <- "teal"; AVG_COLOR <- "navy"; BAR_COLOR <- "blue"
AREA_NAMES <- list(DEU = "Germany", FRA = "France", OECD = "OECD average",
  BEFL = "Flemish Community", BFL = "Flemish Community", BFR = "French Community", UKB = "England")
.qcollect <- new.env(); .qcollect$active <- NULL
.area_flow_labels <- new.env()
check <- function(label, value) {
  if (!isTRUE(value)) stop(paste("FAIL", label), call. = FALSE)
  cat("PASS", label, "\n")
}

items <- data.frame(code = c("OECD", "DEU", "FRA", "EU25", "G20", "RUS"),
  value = c(50, 75, 20, 35, 60, 100), year = c("2022", "2024", "2023", "2021", "2020", "2024"))
sorted <- sort_items(items)
check("averages sort by value alongside countries", identical(sorted$code, c("DEU", "G20", "OECD", "EU25", "FRA")))
check("sorting preserves each area's reference year", identical(sorted$year, c("2024", "2020", "2022", "2021", "2023")))
check("averages retain separate colours", identical(bar_color(sorted$code, "DEU", "FRA"), c("orange", "navy", "navy", "navy", "teal")))
check("numbers use space thousands separators", identical(fmt(1234567.8, 1), "1 234 567.8"))
check("selecting the UK or Belgium highlights their nations and communities",
  identical(bar_color(c("GBR", "UKB", "UKM", "BFL", "DEU"), "GBR", "BEL"), c("orange", "orange", "orange", "teal", "blue")))
now <- as.POSIXct("2026-09-05 12:00:00", tz = "UTC")
check("worker restarts preserve the next weekly deadline",
  snapshot_wait_seconds(now - 6 * 86400, 604800, now) == 86400 &&
  snapshot_wait_seconds(now, 604800, now) == 604800)
check("Russia cannot be selected or ranked", !is_country("RUS") && is_country("DEU"))
geography <- data.frame(REF_AREA = c("DEU", "RUS", "DEU", "DEU"),
  ORIGIN = c("FRA", "FRA", "RUS", "FRA"), DESTINATION = c("DEU", "DEU", "DEU", "RUS"), OBS_VALUE = 1:4)
check("Russia omitted from all geographic roles", nrow(dashboard_rows(geography)) == 1)
con <- textConnection("csv", "w"); write.csv(geography, con, row.names = FALSE); close(con)
check("underlying CSV omits Russia", !grepl("RUS", dashboard_csv(paste(csv, collapse = "\n")), fixed = TRUE))
check("Belgian and UK systems include their parent country",
  area_label("BFL") == "Flemish Community (Belgium)" && area_label("UKB") == "England (United Kingdom)")
remember_area_labels("attainment", data.frame(REF_AREA = "BEFL", REF_AREA_LABEL = "Flemish Region"))
.qcollect$active <- list(list(flow = "attainment"))
check("flow-specific regional labels are preserved", area_label("BEFL") == "Flemish Region (Belgium)")
.qcollect$active <- NULL
check("regional labels do not leak across charts", area_label("BEFL") == "Flemish Community (Belgium)")

# Check the exact supplied notice text, including Unicode and paragraph boundaries.
tagList <- function(...) list(...); p <- function(..., class = NULL) paste0(...)
requested <- paste(readLines("../changes.md", encoding = "UTF-8", warn = FALSE), collapse = "\n")
notices <- paste(unlist(territorial_notices()), collapse = "\n\n")
check("territorial notices match changes.md verbatim", grepl(notices, requested, fixed = TRUE))
AGENCY <- "OECD.EDU.IMEP"
check("source URLs open the flow, version and selection in the public data space",
  data_explorer_url("DSD@FLOW", "2.1", ".A+B..C", "2015") == paste0(
    "https://data-explorer.oecd.org/vis?lc=en&df[ds]=dsDisseminateFinalDMZ&df[id]=DSD%40FLOW&df[ag]=", AGENCY,
    "&df[vs]=2.1&dq=.A%2BB..C&pd=2015%2C&to[TIME_PERIOD]=false&vw=tb"))

# The production selector must never manufacture observations for missing areas.
missing <- data.frame(REF_AREA = c("DEU", "FRA"), TIME_PERIOD = c("2021", "2024"), OBS_VALUE = c("23", ""))
latest <- latest_by_area(missing)
check("entrant-age selection keeps reported years and excludes missing values",
  identical(latest$code, "DEU") && identical(latest$year, "2021") && latest$value == 23)

# Inspect the real local snapshot when present; these checks never fetch the API.
files <- list.files("data/snapshot", pattern = "^q_.*\\.rds$", full.names = TRUE)
if (length(files)) {
  snapshots <- lapply(files, readRDS)
  urls <- vapply(snapshots, function(x) x$url, character(1))
  pick <- function(flow, key) {
    idx <- which(grepl(flow, urls, fixed = TRUE) & grepl(key, urls, fixed = TRUE) & grepl("startPeriod=2015", urls, fixed = TRUE))
    if (!length(idx)) stop(paste("Snapshot missing:", flow, key))
    dashboard_rows(parse_csv(snapshots[[idx[1]]]$body))
  }
  # Peru formerly combined 2024 low/tertiary observations with a 2023 middle share.
  parts <- lapply(c("ISCED11A_0T2", "ISCED11A_3_4", "ISCED11A_5T8"), function(level) {
    rows <- pick("DF_LSO_NEAC_DISTR_EA", paste0("._T.Y25T64.", level, "."))
    rows[rows$AGE == "Y25T64" & rows$SEX == "_T", , drop = FALSE]
  })
  peru <- lapply(common_latest(parts), function(p) p[p$code == "PER", , drop = FALSE])
  check("Peru has a complete common-year attainment distribution",
    all(vapply(peru, nrow, integer(1)) == 1) && length(unique(vapply(peru, function(p) p$year, character(1)))) == 1 &&
    abs(sum(vapply(peru, function(p) p$value, numeric(1))) - 100) <= 0.2)
  cat("Peru reference year:", peru[[1]]$year, "\n")
  for (flow in c("DSD_EAG_SAL_TREND@DF_TCH_STA", "DSD_EAG_SAL_TREND@DF_TCH_ACT",
                 "DSD_EAG_SAL_STA@DF_TCH_REL", "DSD_EAG_SAL_STA@DF_TCH_CHG")) {
    idx <- which(grepl(flow, urls, fixed = TRUE))
    # Catalog ids for relative/change series can evolve; report only exact matches.
    if (!length(idx)) { cat("SKIP snapshot flow id:", flow, "\n"); next }
    check(paste("teacher salary observations present:", flow),
      all(vapply(snapshots[idx], function(x) any(is.finite(val_col(parse_csv(x$body)))), logical(1))))
  }
} else cat("SKIP local snapshot checks: no snapshot installed\n")
cat("REQUESTED CHANGE CORE CHECKS PASS\n")
