# global.R — loaded once at app start. Catalog, constants, and module sourcing.
# R Shiny port of the OECD "Education at a Glance" dashboard. Mirrors the static
# JS app (index.html + js/) page-for-page; data is served from a weekly OECD snapshot.

# Windows does not recognise the Unix locale name C.UTF-8. Launchers that set it
# leave R in the C locale, corrupting module text and Shiny's JSON output.
if (.Platform$OS.type == "windows" && !isTRUE(l10n_info()[["UTF-8"]]))
  Sys.setlocale("LC_CTYPE", ".UTF-8")

suppressPackageStartupMessages({
  library(shiny)
  library(echarts4r)
  library(jsonlite)
  library(httr2)
  library(shinycssloaders)
})   # later + rlang come in as shiny dependencies

APP_DIR <- normalizePath(".", winslash = "/")

# Catalog from the last complete worker generation, or the bundled bootstrap catalog.
source(file.path(APP_DIR, "R", "catalog_runtime.R"))
CATALOG <- load_active_catalog()
SDMX_BASE  <- CATALOG$SDMX_BASE
AGENCY     <- CATALOG$AGENCY
AREA_NAMES <- CATALOG$AREA_NAMES        # named list: code -> English label
FLOWS      <- CATALOG$FLOWS             # named list per dataflow

# ── Palette & role colors (mirrors js/charts.js) ──
PALETTE <- c("#0070CC", "#003865", "#5E9FD4", "#B9D6EE",
             "#8C6BB1", "#6D6E71", "#C8A227", "#94A8BB")
HL_COLOR   <- "#E87722"   # highlight country (orange)
CMP_COLOR  <- "#00877A"   # compare country (teal)
AVG_COLOR  <- "#003865"   # OECD/EU/G20 averages (navy)
BAR_COLOR  <- "#B9D6EE"   # default bar (pale blue)
AXIS_COLOR <- "#45525E"
AVG_CODES  <- c("OECD", "EU25", "EU22", "G20")
# Subnational reporting units that appear alongside their parent country in some flows
# (e.g. UKB/UKM beside GBR in sal_actual). Never rank these as countries.
SUBNAT_CODES <- c("UKB", "UKM", "BEFL", "BEFR", "BFL", "BFR")

SRC <- "OECD Education at a Glance, OECD Data Explorer"

# Reference links shown in the page text and footer.
EAG_URL <- "https://www.oecd.org/en/publications/education-at-a-glance_19991487.html"
# Data Explorer search for the Education at a Glance datasets (exact phrase; the
# unquoted search also returns Government at a Glance).
DATA_EXPLORER_URL <- "https://data-explorer.oecd.org/?lc=en&tm=%22education%20at%20a%20glance%22"

# Broad ISCED-F 2013 fields of education, with the short names used in EAG charts.
BROAD_FIELDS <- c(F01 = "Education", F02 = "Arts and humanities",
  F03 = "Social sciences, journalism and information", F04 = "Business, administration and law",
  F05 = "Natural sciences, mathematics and statistics", F06 = "Information and communication technologies",
  F07 = "Engineering, manufacturing and construction", F08 = "Agriculture, forestry, fisheries and veterinary",
  F09 = "Health and welfare", F10 = "Services")

# Cache-buster for www/ assets: browsers cache app.js/style.css across releases, which
# left users running stale JS after updates. The mtime-derived version string changes
# whenever either file changes, forcing a fresh fetch.
ASSET_V <- format(max(file.mtime(file.path(APP_DIR, "www", c("app.js", "style.css")))),
                  "%Y%m%d%H%M%S")

# ── Chapter / page navigation map (titles here are canonical; mirrors js/app.js) ──
NAV <- list(
  list(id = "A", label = "Education outcomes & earnings", color = "#0070CC", pages = list(
    list(id = "A1", title = "Educational attainment"),
    list(id = "A2", title = "Transition from education to work"),
    list(id = "A3", title = "Labour market outcomes"),
    list(id = "A4", title = "Earnings advantages")
  )),
  list(id = "B", label = "Access, participation & progression", color = "#00877A", pages = list(
    list(id = "B1", title = "Enrolment across the life course"),
    list(id = "B2", title = "Upper secondary & VET"),
    list(id = "B3", title = "Entry to tertiary education"),
    list(id = "B4", title = "Fields of study"),
    list(id = "B5", title = "International student mobility")
  )),
  list(id = "C", label = "Financial resources", color = "#C8A227", pages = list(
    list(id = "C1", title = "Key finance indicators"),
    list(id = "C2", title = "Financing early childhood education"),
    list(id = "C3", title = "Financing primary & lower secondary"),
    list(id = "C4", title = "Financing upper secondary & post-secondary non-tertiary"),
    list(id = "C5", title = "Financing tertiary education")
  )),
  list(id = "D", label = "Teachers & the learning environment", color = "#8C6BB1", pages = list(
    list(id = "D1", title = "Class size & student–teacher ratios"),
    list(id = "D2", title = "The teaching workforce"),
    list(id = "D3", title = "Salaries of teachers & school heads"),
    list(id = "D4", title = "Teaching time"),
    list(id = "D5", title = "Instruction time"),
    list(id = "D6", title = "Organisation of compulsory education")
  ))
)

# Expenditure on educational institutions as a share of GDP, from OECD's finance full
# dataset (DF_UOE_FIN_INDIC_SOURCE_NATURE), which carries the latest years; the
# stand-alone %-of-GDP dataflow stopped being updated after 2021.
EXP_GDP_FILTERS <- function(level, source = "_T") list(MEASURE = "EXP", EDUCATION_LEV = level,
  EXP_SOURCE = source, EXP_DESTINATION = "INST_EDU", EXPENDITURE_TYPE = "DIR_EXP",
  PRICE_BASE = "_Z", UNIT_MEASURE = "PT_B1GQ", Q_SHEET = "SOURCE")

# Pages that were merged into others; old shared links land on their new home.
PAGE_ALIASES <- c(A5 = "A3", A6 = "A1")

# Chapter color for a page id (e.g. "A3" -> blue). Overview/profile -> OECD blue.
chapter_of <- function(id) {
  for (ch in NAV) for (pg in ch$pages) if (pg$id == id) return(ch)
  NULL
}
page_color <- function(id) {
  ch <- chapter_of(id); if (is.null(ch)) "#003865" else ch$color
}

# ── Source the pipeline, charts, UI helpers, and page modules ──
source(file.path(APP_DIR, "R", "sdmx.R"),        local = FALSE, encoding = "UTF-8")
source(file.path(APP_DIR, "R", "charts.R"),      local = FALSE, encoding = "UTF-8")
source(file.path(APP_DIR, "R", "ui_helpers.R"),  local = FALSE, encoding = "UTF-8")

# Page modules each append to the PAGES registry (a named list: id -> page object).
# Set SKIP_PAGE_AUTOLOAD=TRUE before sourcing (see tools/check_page.R) to load pages
# selectively — used by the per-page verification harness.
PAGES <- list()
if (!exists("SKIP_PAGE_AUTOLOAD") || !isTRUE(SKIP_PAGE_AUTOLOAD)) {
  for (f in list.files(file.path(APP_DIR, "R", "pages"), pattern = "\\.R$", full.names = TRUE)) {
    source(f, local = FALSE, encoding = "UTF-8")
  }
}

# ── weekly snapshot refresh ──
# The web process is a snapshot consumer. A separate worker runs snapshot_job.R and
# publishes machine-readable state here for orchestration and IT monitoring.
shiny::addResourcePath("healthz", SNAP_HEALTH_DIR)
if (!file.exists(SNAP_HEALTH_FILE))
  try(write_snapshot_health(message = "Awaiting the snapshot worker"), silent = TRUE)
