# Verify chart factories: per-bar colors, top-of-chart ordering, series structure.
suppressPackageStartupMessages({library(echarts4r); library(jsonlite); library(httr2)})
APP_DIR <- normalizePath(".", winslash = "/")
CATALOG <- fromJSON(file.path(APP_DIR, "data", "catalog.json"), simplifyVector = FALSE)
SDMX_BASE <- CATALOG$SDMX_BASE; AGENCY <- CATALOG$AGENCY
AREA_NAMES <- CATALOG$AREA_NAMES; FLOWS <- CATALOG$FLOWS
PALETTE <- c("#0070CC","#003865","#5E9FD4","#B9D6EE","#8C6BB1","#6D6E71","#C8A227","#94A8BB")
HL_COLOR<-"#E87722"; CMP_COLOR<-"#00877A"; AVG_COLOR<-"#003865"; BAR_COLOR<-"#B9D6EE"
AXIS_COLOR<-"#45525E"; AVG_CODES<-c("OECD","EU25","EU22","G20")
source("R/charts.R")

items <- data.frame(
  code  = c("DEU","FRA","OECD","USA","JPN","EU25"),
  value = c(39.6, 51.2, 48.7, 52.1, 66.4, 45.0),
  year  = c("2024","2024","2023","2024","2024","2023"),
  stringsAsFactors = FALSE)

ch <- barH(items, list(unit = "%", max = 100), country = "DEU", country2 = "FRA")
op <- ch$x$opts
cat("== barH ==\n")
cat("y-axis category order (bottom->top):\n  ",
    paste(op$yAxis[[1]]$data, collapse = " | "), "\n")
d <- op$series[[1]]$data
cat("series data (value / itemStyle color):\n")
for (i in seq_along(d)) {
  it <- d[[i]]
  col <- if (!is.null(it$itemStyle)) it$itemStyle$color else "(none)"
  cat(sprintf("  %-24s %6s   %s\n",
      op$yAxis[[1]]$data[[i]], it$value %||% it, col))
}

cat("\n== lineChart ==\n")
lc <- lineChart(c("2000","2010","2020"),
  list(list(label="Germany", data=c(20,30,40), color=HL_COLOR),
       list(label="OECD average", data=c(25,33,45), color=AVG_COLOR)))
cat("  series:", length(lc$x$opts$series),
    " names:", paste(sapply(lc$x$opts$series, function(s) s$name), collapse=", "),
    " colors:", paste(unlist(lc$x$opts$color), collapse=", "), "\n")

cat("\n== stackedH ==\n")
sh <- stackedH(c("Germany","France"),
  list(list(label="Below upper sec", data=c(15,20), color=PALETTE[4]),
       list(label="Upper secondary", data=c(45,40), color=PALETTE[3]),
       list(label="Tertiary", data=c(40,40), color=PALETTE[1])), list(unit="%", max=100))
cat("  series:", length(sh$x$opts$series),
    " stacks:", paste(unique(sapply(sh$x$opts$series, function(s) s$stack)), collapse=","), "\n")
cat("DONE\n")

cat("\n== REGRESSION: grouped/stacked label-value pairing ==\n")
# .wide must reverse labels AND data together; reversing only labels silently pairs
# every value with the mirror-image category (bug found via CSV export 2026-07-12).
gp <- stackedH(c("TOP","BOTTOM"), list(list(label="S", data=c(111, 222), color="#111")), list())
it <- gp$x$opts$series[[1]]$data
pair <- vapply(it, function(d) paste(unlist(d$value), collapse="="), character(1))
cat("  pairs:", paste(pair, collapse=" | "), "\n")
stopifnot(any(grepl("111=TOP|TOP=111", pair)), any(grepl("222=BOTTOM|BOTTOM=222", pair)))
cat("  PAIRING OK\n")

cat("\n== REGRESSION: empty charts have no incomplete coordinate system ==\n")
empty_charts <- list(barH(items[FALSE, ]), groupedH(character(), list()),
                     stackedH(character(), list()), lineChart(character(), list()))
for (empty in empty_charts) {
  opts <- empty$x$opts
  stopifnot(!length(opts$series), !length(opts$xAxis), !length(opts$yAxis),
            identical(opts$title[[1]]$text, "No data"),
            isTRUE(opts$aria$enabled))
}
cat("  EMPTY CHARTS OK\n")
