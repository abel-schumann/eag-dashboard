# Offline checks for the resilience/parity improvements:
#  1. lineChart adds 2008/2020 event markLines when those years are in range
#  2. barH tooltip formatter embeds per-bar years
#  3. .fetch_csv serves a stale cached copy when the network fails
# Run from shiny/ dir: Rscript tools/test_improvements.R
suppressPackageStartupMessages({library(echarts4r); library(jsonlite); library(httr2)})
APP_DIR <- normalizePath(".", winslash = "/")
CATALOG <- fromJSON(file.path(APP_DIR, "data", "catalog.json"), simplifyVector = FALSE)
SDMX_BASE <- CATALOG$SDMX_BASE; AGENCY <- CATALOG$AGENCY
AREA_NAMES <- CATALOG$AREA_NAMES; FLOWS <- CATALOG$FLOWS
PALETTE <- c("#0070CC","#003865","#5E9FD4","#B9D6EE","#8C6BB1","#6D6E71","#C8A227","#94A8BB")
HL_COLOR <- "#E87722"; CMP_COLOR <- "#00877A"; AVG_COLOR <- "#003865"; BAR_COLOR <- "#B9D6EE"
AXIS_COLOR <- "#45525E"; AVG_CODES <- c("OECD","EU25","EU22","G20")
source("R/charts.R")

ok <- TRUE
chk <- function(what, cond) {
  cat(sprintf("  %-46s %s\n", what, if (isTRUE(cond)) "PASS" else "FAIL"))
  if (!isTRUE(cond)) ok <<- FALSE
}

cat("== 1. event markers ==\n")
lc <- lineChart(as.character(2005:2022),
  list(list(label = "Germany", data = seq(20, 37, 1), color = HL_COLOR)))
ml <- lc$x$opts$series[[1]]$markLine
chk("markLine present on first series", !is.null(ml))
mvals <- tryCatch(vapply(ml$data, function(d) as.character(d$xAxis), ""),
                  error = function(e) character(0))
chk("2008 + 2020 markers", all(c("2008", "2020") %in% mvals))
mlabs <- tryCatch(vapply(ml$data, function(d) d$label$formatter %||% "", ""),
                  error = function(e) character(0))
chk("each marker has its OWN label", setequal(mlabs, c("Financial crisis", "COVID-19")))
lc2 <- lineChart(as.character(2021:2024), list(list(label = "X", data = 1:4)))
chk("no markers when out of range", is.null(lc2$x$opts$series[[1]]$markLine))

cat("== 2. barH year tooltip ==\n")
items <- data.frame(code = c("DEU", "FRA", "OECD"), value = c(39.6, 51.2, 48.7),
                    year = c("2024", "2023", NA), stringsAsFactors = FALSE)
bh <- barH(items, list(unit = "%"), country = "DEU")
fmt_js <- bh$x$opts$tooltip$formatter
chk("formatter embeds years array", grepl('"2024"', fmt_js) && grepl('"2023"', fmt_js))
chk("NA year becomes empty string", !grepl('"NA"', fmt_js))
chk("array-robust value extraction", grepl("Array.isArray", fmt_js, fixed = TRUE))

cat("== 3. snapshot store ==\n")
APP_DIR <- file.path(tempdir(), "snaptest")    # isolated store, not the real snapshot
source("R/sdmx.R")
url <- "http://example.invalid/hit"
saveRDS(list(url = url, t = 0, body = "HDR\nA,1"), .snap_path(url))
.fetch_csv_network <- function(url) stop("simulated outage")          # override in global env
got <- tryCatch(.fetch_csv(url), error = function(e) paste("ERROR:", conditionMessage(e)))
chk("snapshot entry served regardless of age", identical(got, "HDR\nA,1"))
got2 <- tryCatch(.fetch_csv("http://example.invalid/miss"), error = function(e) "propagated")
chk("miss + network failure propagates", identical(got2, "propagated"))

cat(if (ok) "ALL PASS\n" else "SOME FAILURES\n")
if (!ok) quit(status = 1)
