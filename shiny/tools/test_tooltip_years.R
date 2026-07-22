# Offline regression tests for reference-year propagation in horizontal charts.
# Run from shiny/: Rscript tools/test_tooltip_years.R
suppressPackageStartupMessages({
  library(echarts4r)
  library(jsonlite)
  library(httr2)
})

APP_DIR <- normalizePath(".")
dir.create(file.path(APP_DIR, "data", "snapshot", "healthz"), recursive = TRUE, showWarnings = FALSE)
source("global.R")

ok <- TRUE
chk <- function(what, condition) {
  passed <- isTRUE(condition)
  cat(sprintf("  %-62s %s\n", what, if (passed) "PASS" else "FAIL"))
  if (!passed) ok <<- FALSE
}

latest <- function(code, value, year) {
  data.frame(code = code, value = value, year = year, stringsAsFactors = FALSE)
}

cat("== reference-year propagation ==\n")
ratio <- same_year_ratio(
  latest(c("DEU", "FRA"), c(40, 30), c("2024", "2024")),
  latest(c("DEU", "FRA"), c(100, 60), c("2024", "2023")),
  c("DEU", "FRA"), multiplier = 100)
chk("same-year ratio preserves year", identical(ratio$year[1], "2024"))
chk("mismatched ratio has no plotted value/year", is.na(ratio$value[2]) && is.na(ratio$year[2]))

combined <- same_year_add(
  latest(c("DEU", "FRA"), c(10, 20), c("2024", "2024")),
  latest(c("DEU", "FRA"), c(5, 7), c("2024", "2023")),
  c("DEU", "FRA"))
chk("same-year combined observation carries year", identical(combined$year[1], "2024"))
chk("mismatched combined observation is NA", is.na(combined$value[2]) && is.na(combined$year[2]))

split <- same_year_split(
  latest(c("DEU", "FRA"), c(75, 30), c("2024", "2024")),
  latest(c("DEU", "FRA"), c(25, 70), c("2024", "2023")),
  c("DEU", "FRA"))
chk("same-year split has one reference year", identical(split$year[1], "2024"))
chk("same-year split sums to 100", isTRUE(all.equal(split$first_value[1] + split$second_value[1], 100)))
chk("mismatched split is NA", is.na(split$first_value[2]) && is.na(split$second_value[2]))

items <- data.frame(code = c("DEU", "FRA"), value = c(40, 30),
                    year = c("2024", "2023"), stringsAsFactors = FALSE)
bar <- barH(items, list(unit = "%"), country = "DEU")
group <- groupedH(c("Germany", "France"), list(
  list(label = "Women", data = c(40, 30), years = c("2024", "2023")),
  list(label = "Men", data = c(35, 25), years = c("2024", "2023"))
), list(unit = "%"))
stack <- stackedH(c("Germany", "France"), list(
  list(label = "Current", data = c(75, 60), years = c("2024", "2023")),
  list(label = "Capital", data = c(25, 40), years = c("2024", "2023"))
), list(unit = "%"))
chk("barH receives a year for every observation", grepl("2024", bar$x$opts$tooltip$formatter, fixed = TRUE) &&
      grepl("2023", bar$x$opts$tooltip$formatter, fixed = TRUE))
chk("groupedH tooltip carries every series year", grepl("2024", group$x$opts$tooltip$formatter, fixed = TRUE) &&
      grepl("2023", group$x$opts$tooltip$formatter, fixed = TRUE))
chk("stackedH tooltip carries every series year", grepl("2024", stack$x$opts$tooltip$formatter, fixed = TRUE) &&
      grepl("2023", stack$x$opts$tooltip$formatter, fixed = TRUE))

if (!ok) quit(status = 1)
cat("TOOLTIP YEARS OK\n")
