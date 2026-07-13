# Install the R packages the dashboard needs (run once). Binary CRAN packages —
# no compilation required on Windows/macOS.
#   Rscript install.R
pkgs <- c(
  "shiny",            # web framework (brings later + rlang, used by the snapshot layer)
  "echarts4r",        # interactive charts (bar / stacked / grouped / line)
  "jsonlite",         # read the generated catalog.json
  "httr2",            # SDMX API requests
  "shinycssloaders",  # per-panel loading spinners
  "chromote"          # PDF country briefs via headless Chrome (falls back to HTML without it)
)
have <- rownames(installed.packages())
need <- setdiff(pkgs, have)
if (length(need)) {
  message("Installing: ", paste(need, collapse = ", "))
  # Respect a pre-configured repo (e.g. RSPM binaries on CI) so packages don't
  # have to compile from source; fall back to CRAN when none is set.
  repos <- getOption("repos")
  if (!length(repos) || identical(unname(repos["CRAN"]), "@CRAN@"))
    repos <- "https://cloud.r-project.org"
  install.packages(need, repos = repos)
} else {
  message("All required packages already installed.")
}
