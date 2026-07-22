# Install the R packages the dashboard needs (run once).
#   Rscript install.R
#
# If renv.lock is present, it is authoritative. Set EAG_SKIP_RENV=1 only for a
# deliberately unpinned development install.
pkgs <- c(
  "shiny",            # web framework (brings later + rlang, used by the snapshot layer)
  "echarts4r",        # interactive charts (bar / stacked / grouped / line)
  "jsonlite",         # read the generated catalog.json
  "httr2",            # SDMX API requests
  "shinycssloaders",  # per-panel loading spinners
  "chromote"          # PDF country briefs via headless Chrome; production has no HTML fallback
)
# Fallback direct pins are used only when the lockfile is deliberately bypassed.
# Normal development, CI and Docker all restore the complete transitive renv lock.
pins <- c(
  shiny = "1.14.0",
  echarts4r = "0.5.0",
  jsonlite = "2.0.0",
  httr2 = "1.2.3",
  shinycssloaders = "1.1.0",
  chromote = "0.5.1"
)
repos <- getOption("repos")
if (!length(repos) || identical(unname(repos["CRAN"]), "@CRAN@"))
  repos <- "https://cloud.r-project.org"

lockfile <- file.path(getwd(), "renv.lock")
use_renv <- file.exists(lockfile) &&
  !tolower(Sys.getenv("EAG_SKIP_RENV", "false")) %in% c("1", "true", "yes", "on")

if (use_renv) {
  if (!requireNamespace("renv", quietly = TRUE)) {
    message("Installing renv so the lockfile can be restored.")
    install.packages("renv", repos = repos)
  }
  renv::restore(lockfile = lockfile, library = .libPaths()[1], prompt = FALSE)
} else {
  if (tolower(Sys.getenv("EAG_SKIP_VERSION_PINS", "false")) %in% c("1", "true", "yes", "on")) {
    have <- rownames(installed.packages())
    need <- setdiff(pkgs, have)
    if (length(need)) install.packages(need, repos = repos)
    else message("All required packages already installed.")
  } else {
    if (!requireNamespace("remotes", quietly = TRUE)) {
      message("Installing remotes for exact package pins.")
      install.packages("remotes", repos = repos)
    }
    have <- rownames(installed.packages())
    need <- names(pins)[vapply(names(pins), function(p)
      !(p %in% have && identical(as.character(packageVersion(p)), pins[[p]])), logical(1))]
    if (length(need)) {
      message("Installing pinned packages: ", paste(sprintf("%s=%s", need, pins[need]), collapse = ", "))
      for (p in need)
        remotes::install_version(p, version = pins[[p]], repos = repos, upgrade = "never")
    } else message("All pinned packages already installed.")
  }
}
