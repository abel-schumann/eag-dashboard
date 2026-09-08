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

cat("== same-year and bounded-share contracts ==\n")
part <- function(values, years = c("2023", "2024"), area = "PER")
  data.frame(REF_AREA = area, TIME_PERIOD = years, OBS_VALUE = values)
parts <- common_latest(list(part(c(50, 60)), part(30, "2023"), part(c(20, 40))))
chk("distributions select latest common year", all(vapply(parts, function(p) p$year == "2023", logical(1))))
chk("same-year distribution retains published values", identical(vapply(parts, function(p) p$value, numeric(1)), c(50, 30, 20)))
bad <- common_latest(list(part(69.3615, "2023", "OECD"), part(36.3527, "2023", "OECD")))
chk("non-additive aggregate means are omitted, not rescaled", all(vapply(bad, nrow, integer(1)) == 0))
missing <- common_latest(list(part(60, "2024"), part(NA_real_, "2024")))
chk("missing distribution components are not zero", all(vapply(missing, nrow, integer(1)) == 0))
chk("empty distribution input returns empty maps", nrow(common_latest(list(data.frame(), part(50, "2024")))[[1]]) == 0)
raw <- data.frame(OBS_VALUE = c(275.9684, 13764, 150, 0), UNIT_MEASURE = c("PT_EXP", "PT_OTE_S13", "PT_EARN_WR_ISCED11A_3", "PT_EXP"))
chk("invalid funding shares rejected; earnings indices retained", identical(val_col(raw), c(NA_real_, NA_real_, 150, 0)))
chk("range checks preserve raw source observations", raw$OBS_VALUE[1] == 275.9684)
overflow <- vet_rows
overflow$OBS_VALUE[1] <- 101
chk("VET numerator above denominator is rejected", !"DEU" %in% derive_vet_share(overflow, "ISCED11_35", "ISCED11_3")$code)

attainment_levels <- c("ISCED11A_0T2", "ISCED11A_3_4", "ISCED11A_5T8")
fixture_rows <- lapply(attainment_levels, function(level) {
  url <- sdmx_query_url("attainment", list(
    SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = level), start = "2015")
  parse_csv(.snapshot_fixture_csv(url))
})
fixture_parts <- common_latest(fixture_rows)
fixture_totals <- if (all(vapply(fixture_parts, nrow, integer(1)) > 0))
  Reduce(`+`, lapply(fixture_parts, function(part) part$value)) else numeric(0)
chk("browser fixture supplies complete attainment distributions",
    length(fixture_totals) > 0 && all(abs(fixture_totals - 100) < 1e-8) &&
      all(vapply(fixture_parts, function(part) all(nzchar(part$year)), logical(1))))

cat("== complete outbound denominators ==\n")
counts <- enrol_rows
counts$OBS_VALUE[1] <- NA_real_
counts$OBS_STATUS <- "A"
counts$OBS_STATUS[1] <- "O"
out <- derive_outbound_destinations(origin_rows, counts, "DEU", c("ISCED11_5", "ISCED11_6"))
chk("missing tertiary level excludes host denominator", !"AUT" %in% out$code)
counts$OBS_STATUS[1] <- "K"
out <- derive_outbound_destinations(origin_rows, counts, "DEU", c("ISCED11_5", "ISCED11_6"))
chk("explicit included-elsewhere flag permits host total", "AUT" %in% out$code)
old_origin <- origin_rows[1, ]; old_origin$TIME_PERIOD <- "2022"
old_counts <- enrol_rows[1:2, ]; old_counts$TIME_PERIOD <- "2022"
out <- derive_outbound_destinations(rbind(origin_rows, old_origin), rbind(enrol_rows, old_counts), "DEU", c("ISCED11_5", "ISCED11_6"))
chk("outbound hosts use a single widest-coverage year", identical(unique(out$year), "2024"))
absent <- derive_outbound_destinations(origin_rows, enrol_rows[-1, ], "DEU", c("ISCED11_5", "ISCED11_6"))
chk("absent tertiary level is not treated as zero", !"AUT" %in% absent$code)

cat("== profile and provenance ==\n")
env <- environment(PAGES$profile$server)
spark <- get("spark_svg", env)(list(years = c("2020", "2022", "2024"), values = c(1, 2, 3)),
                              list(years = c("2022", "2023", "2024"), values = c(1, 2, 3)))
chk("sparklines align common calendar years", grepl('points="55,27 82.5,15 110,3"', spark, fixed = TRUE) && grepl('points="0,27 55,15 110,3"', spark, fixed = TRUE))
ind <- get("INDICATORS", env)[[1]]
a <- get("analyse", env)(data.frame(REF_AREA = c("DEU", "FRA", "OECD"), TIME_PERIOD = c("2024", "2022", "2023"), OBS_VALUE = c(40, 45, 44)), ind, "DEU", "FRA")
html <- get("card", env)(ind, a, "DEU", "FRA")
chk("profile shows each country and OECD reference year", all(vapply(c("(2024)", "(2022)", "(2023)"), grepl, logical(1), x = html, fixed = TRUE)))
filters_html <- as.character(tagList(.prov_filters(list(flow = "students_abroad", filters = list()))))
chk("source filters include singleton pins", grepl("UNIT_MEASURE", filters_html) && !grepl("No additional filters", filters_html))
chk("profile declares a complete snapshot fetch contract", is.function(PAGES$profile$snapshot_fetch))
fields <- latest_area_rows(data.frame(REF_AREA = c("LUX", "LUX", "DEU"), TIME_PERIOD = c("2021", "2024", "2023"), OBS_VALUE = 1))
chk("category comparisons do not backfill older fields", identical(fields$TIME_PERIOD, c("2024", "2023")))
chk("B4 explains shared field/level country comparisons",
    grepl("Choose a field and education level", as.character(PAGES$B4$ui())) &&
    grepl("Both charts compare all reporting countries", as.character(PAGES$B4$ui())))
chk("D6 starting age is scoped to selected level", grepl("starting age of the selected education level", as.character(PAGES$D6$ui())))

cat("== compulsory curriculum ==\n")
subjects <- data.frame(REF_AREA = "ITA", SUBJ_TYPE = c("FXTM", "RELI", "PHED", "NCOMPUL", "READ"),
  TIME_PERIOD = c("2025", "2025", "2025", "2025", "2024"),
  OBS_VALUE = c(89.92806, 7.19424, 2.8777, 20, 10))
curriculum <- compulsory_subject_rows(subjects, "ITA")
chk("Italy flexible curriculum remains in compulsory total", "FXTM" %in% curriculum$SUBJ_TYPE && abs(sum(curriculum$.val) - 100) < 0.001)
chk("non-compulsory and older subjects are excluded", !any(c("NCOMPUL", "READ") %in% curriculum$SUBJ_TYPE))
subjects$SUBJ_TYPE[1:2] <- c("OSCH", "OSTU")
chk("school/student-chosen compulsory categories retained", all(c("OSCH", "OSTU") %in% compulsory_subject_rows(subjects, "ITA")$SUBJ_TYPE))
newest_missing <- rbind(part(40, "2023"), part(NA_real_, "2024"))
chk("all-missing placeholder year does not hide latest data", identical(latest_area_rows(newest_missing)$TIME_PERIOD, "2023"))
origin_groups <- data.frame(REF_AREA = "DEU", ORIGIN = c("FRA", "ITA", "E"),
                           TIME_PERIOD = c("2023", "2023", "2024"), OBS_VALUE = c(10, 20, 50))
origins <- get("top10_by_dim", environment(PAGES$B5$server))(origin_groups, "ORIGIN")
chk("regional-only newer mobility year cannot hide countries", setequal(origins$code, c("FRA", "ITA")) && all(origins$year == "2023"))

if (!ok) quit(status = 1)
cat("DATA CONTRACTS OK\n")
