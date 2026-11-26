# Offline contracts for published observations, completeness and provenance.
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
# Every chart has its own buttons: no toggle group may drive charts in more than one panel.
own_buttons <- function(pid) {
  units <- panel_units(as.character(PAGES[[pid]]$ui()))
  inputs <- unlist(lapply(units, function(u) names(u$toggles)))
  !anyDuplicated(inputs) && all(vapply(units, function(u) length(u$outputs) <= 1 || !length(u$toggles), logical(1)))
}
for (pid in c("A3", "B4", "D3", "D4", "D5", "D6"))
  chk(paste(pid, "charts have their own buttons"), own_buttons(pid))
chk("B4 field selection drives only the share-of-women chart",
    identical(Filter(function(u) "b4-field" %in% names(u$toggles), panel_units(as.character(PAGES$B4$ui())))[[1]]$outputs, "ch_b4_women"))
chk("D6 has no reporting-area toggle", !grepl("d6-areas", as.character(PAGES$D6$ui()), fixed = TRUE))
chk("regional entities are dropped, Belgian and UK systems kept",
    identical(is_system(c("DEU", "BFL", "BEFR", "UKB", "OECD", "CA10", "ES11", "US01")),
              c(TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, FALSE)))
chk("Data Explorer links merge a chart's selections per dimension",
    identical(merge_keys(c(".A.X._T", ".A.Y._T", ".A..B")), ".A.._T+B"))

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
