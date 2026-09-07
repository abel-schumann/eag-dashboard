# Offline checks for the resilience/parity improvements:
#  1. lineChart adds 2008/2020 event markLines when those years are in range
#  2. barH tooltip formatter embeds per-bar years
#  3. snapshot reads/writes, read-only production mode and health are safe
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
.snapshot_contract_id <- function() "isolated-test-contract"
url <- "http://example.invalid/hit"
saveRDS(list(url = url, t = 0, body = "HDR\nA,1"), .snap_path(url))
.fetch_csv_network <- function(url) stop("simulated outage")          # override in global env
got <- tryCatch(.fetch_csv(url), error = function(e) paste("ERROR:", conditionMessage(e)))
chk("snapshot entry served regardless of age", identical(got, "HDR\nA,1"))
got2 <- tryCatch(.fetch_csv("http://example.invalid/miss"), error = function(e) "propagated")
chk("miss + network failure propagates", identical(got2, "propagated"))

obj2 <- list(url = url, t = 2, body = "HDR\nA,2")
.write_rds_atomic(obj2, .snap_path(url))
chk("atomic RDS replacement is readable", identical(readRDS(.snap_path(url))$body, obj2$body))

old_rollover <- getOption("eag.allow_period_rollover")
options(eag.allow_period_rollover = TRUE)
old_url <- "http://example.invalid/data?startPeriod=2010&endPeriod=2025"
new_url <- "http://example.invalid/data?startPeriod=2010&endPeriod=2026"
saveRDS(list(url = old_url, t = 3, body = "HDR\nROLLED,1"), .snap_path(old_url))
.snapshot_rollover_index <- NULL
rolled <- tryCatch(.fetch_csv(new_url), error = function(e) NULL)
chk("annual rollover rekeys the last complete body", identical(rolled, "HDR\nROLLED,1") &&
      identical(readRDS(.snap_path(new_url))$url, new_url))
chk("rollover preserves the original fetch timestamp", identical(readRDS(.snap_path(new_url))$t, 3))
options(eag.allow_period_rollover = old_rollover)

old_ro <- Sys.getenv("EAG_SNAPSHOT_READ_ONLY", unset = NA_character_)
Sys.setenv(EAG_SNAPSHOT_READ_ONLY = "true")
network_called <- FALSE
.fetch_csv_network <- function(url) { network_called <<- TRUE; stop("should not run") }
ro <- tryCatch(.fetch_csv("http://example.invalid/readonly-miss"), error = conditionMessage)
chk("production miss never calls network", !network_called && grepl("snapshot", ro, ignore.case = TRUE))
if (is.na(old_ro)) Sys.unsetenv("EAG_SNAPSHOT_READ_ONLY") else Sys.setenv(EAG_SNAPSHOT_READ_ONLY = old_ro)

.write_json_atomic(list(schema = 1L, end_period = default_end_period(), count = 1L,
                        contract_id = .snapshot_contract_id(),
                        queries = basename(.snap_path(url))), SNAP_MANIFEST_FILE)
mark_snapshot_success()
h <- write_snapshot_health()
chk("health reports complete readable snapshot", h$status == "ready" && h$entries == 1L && h$readable == 1L)
chk("health JSON is machine-readable", !is.null(fromJSON(SNAP_HEALTH_FILE)$status))
Sys.setFileTime(SNAP_SUCCESS_FILE, Sys.time() - 48 * 3600)
chk("two-day-old snapshot stays ready on weekly schedule", snapshot_status(validate = FALSE)$status == "ready")
Sys.setFileTime(SNAP_SUCCESS_FILE, Sys.time() - 7 * 24 * 3600)
chk("weekly deadline retains the refresh grace period", snapshot_status(validate = FALSE)$status == "ready")
Sys.setFileTime(SNAP_SUCCESS_FILE, Sys.time() - 9 * 24 * 3600)
chk("overdue weekly refresh is reported as stale", snapshot_status(validate = FALSE)$status == "stale")
mark_snapshot_success()

chk("default query end follows current year", identical(default_end_period(), format(Sys.Date(), "%Y")))
original_contract <- .snapshot_contract_id
.snapshot_contract_id <- function() "changed-test-contract"
chk("changed query contract requires snapshot rebuild", snapshot_status(validate = FALSE)$status == "degraded")
.snapshot_contract_id <- original_contract
u <- sdmx_query_url("attainment", list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_5T8"))
chk("query URL uses dynamic endPeriod", grepl(paste0("endPeriod=", format(Sys.Date(), "%Y")), u, fixed = TRUE))

cat(if (ok) "ALL PASS\n" else "SOME FAILURES\n")
if (!ok) quit(status = 1)
