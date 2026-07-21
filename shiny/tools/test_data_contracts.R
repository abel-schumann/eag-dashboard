# Offline semantic contracts for derived B2 and B5 data.
# Run from shiny/: Rscript tools/test_data_contracts.R
suppressPackageStartupMessages({library(jsonlite); library(httr2)})

APP_DIR <- normalizePath(".")
dir.create(file.path(APP_DIR, "data", "snapshot", "healthz"), recursive = TRUE, showWarnings = FALSE)
source("global.R")

ok <- TRUE
chk <- function(what, condition) {
  passed <- isTRUE(condition)
  cat(sprintf("  %-62s %s\n", what, if (passed) "PASS" else "FAIL"))
  if (!passed) ok <<- FALSE
}

cat("== B2 VET share ==\n")
vet_rows <- data.frame(
  REF_AREA = c("DEU", "DEU", "FRA", "FRA", "FRA", "ITA", "ITA"),
  EDUCATION_LEV = c("ISCED11_35", "ISCED11_3", "ISCED11_35", "ISCED11_35", "ISCED11_3", "ISCED11_35", "ISCED11_3"),
  TIME_PERIOD = c("2024", "2024", "2024", "2023", "2023", "2024", "2024"),
  OBS_VALUE = c(40, 100, 30, 24, 60, 10, 0), stringsAsFactors = FALSE
)
vet <- derive_vet_share(vet_rows, "ISCED11_35", "ISCED11_3")
deu <- vet[vet$code == "DEU", , drop = FALSE]
fra <- vet[vet$code == "FRA", , drop = FALSE]
ita <- vet[vet$code == "ITA", , drop = FALSE]
chk("VET share uses the matching year", nrow(deu) == 1 && deu$value == 40 && deu$year == "2024")
chk("VET share selects the latest common year", nrow(fra) == 1 && fra$value == 40 && fra$year == "2023")
chk("VET share rejects zero denominators", nrow(ita) == 0)
chk("VET shares stay within 0-100", all(is.na(vet$value) | (vet$value >= 0 & vet$value <= 100)))
chk("VET result has no duplicate area-year", !anyDuplicated(paste(vet$code, vet$year, sep = "\r")))

school <- complement_latest(
  data.frame(code = c("DEU", "FRA"), value = c(40, 75), year = c("2024", "2023")),
  c("DEU", "FRA"))
chk("VET complement preserves source years", all(school$year == c("2024", "2023")))
chk("VET complement stays within 0-100", all(school$value >= 0 & school$value <= 100))
chk("VET components sum to 100", all.equal(school$value + c(40, 75), c(100, 100)) == TRUE)

cat("== B5 outbound destination distribution ==\n")
origin_rows <- data.frame(
  REF_AREA = c("AUT", "NLD", "NLD", "FRA", "DEU"),
  ORIGIN = c("DEU", "DEU", "DEU", "DEU", "DEU"),
  TIME_PERIOD = c("2024", "2023", "2024", "2023", "2024"),
  OBS_VALUE = c(50, 25, 25, 40, 99),
  REF_AREA_LABEL = c("Austria", "Netherlands", "Netherlands", "France", "Germany"),
  stringsAsFactors = FALSE
)
enrol_rows <- data.frame(
  REF_AREA = c("AUT", "AUT", "NLD", "NLD", "FRA", "FRA"),
  EDUCATION_LEV = c("ISCED11_5", "ISCED11_6", "ISCED11_5", "ISCED11_6", "ISCED11_5", "ISCED11_6"),
  MOBILITY = rep("MOB", 6),
  TIME_PERIOD = rep("2024", 6),
  OBS_VALUE = c(60, 40, 100, 100, 50, 50), stringsAsFactors = FALSE
)
dest <- derive_outbound_destinations(origin_rows, enrol_rows, "DEU",
                                     c("ISCED11_5", "ISCED11_6"))
chk("destination join keeps only same-year hosts", setequal(dest$code, c("AUT", "NLD")))
chk("destination values use same-year shares and counts", all.equal(dest$value, c(50, 50)) == TRUE)
chk("destination distribution sums to 100", isTRUE(all.equal(sum(dest$value), 100)))
chk("destination values stay within 0-100", all(dest$value >= 0 & dest$value <= 100))
chk("destination rows have one year per host", !anyDuplicated(paste(dest$code, dest$year, sep = "\r")))
chk("destination years are propagated", all(dest$year == "2024"))

duplicate_origin <- rbind(origin_rows, origin_rows[1, ])
duplicate_error <- tryCatch({
  derive_outbound_destinations(duplicate_origin, enrol_rows, "DEU", c("ISCED11_5", "ISCED11_6"))
  FALSE
}, error = function(e) TRUE)
chk("duplicate origin host-year observations are rejected", duplicate_error)

if (!ok) quit(status = 1)
cat("DATA CONTRACTS OK\n")
