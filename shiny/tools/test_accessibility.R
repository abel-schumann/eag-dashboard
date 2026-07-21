# Focused static checks for the accessibility, mobile and privacy shell.
# These deliberately avoid launching Shiny: they run quickly in CI and catch
# regressions in the app chrome without depending on live OECD data.

read_text <- function(path) paste(readLines(path, encoding = "UTF-8", warn = FALSE), collapse = "\n")
has <- function(text, pattern) {
  grepl(pattern, text, fixed = TRUE)
}
expect_has <- function(path, pattern) {
  txt <- read_text(path)
  if (!has(txt, pattern)) stop(sprintf("Missing %s in %s", pattern, path), call. = FALSE)
}
expect_absent <- function(path, pattern) {
  txt <- read_text(path)
  if (has(txt, pattern)) stop(sprintf("Unexpected %s in %s", pattern, path), call. = FALSE)
}

expect_has("ui.R", "id = \"navOverlay\"")
expect_has("ui.R", "tabindex = \"-1\"")
expect_has("ui.R", "`aria-controls` = \"nav\"")
expect_has("ui.R", "uiOutput(\"freshness_badge\", inline = TRUE)")
expect_has("server.R", "snapshot_status(validate = FALSE)$status")
expect_has("server.R", "Using last complete snapshot")
expect_has("server.R", "stale = \"Using last complete snapshot\"")
expect_has("server.R", "Data snapshot loading")
expect_has("server.R", "Sys.getenv(\"EAG_DEFAULT_COUNTRY\"")
expect_has("R/ui_helpers.R", "tags$a(class = \"nav-item\"")
expect_has("R/ui_helpers.R", "tags$button(type = \"button\", class = \"nav-chapter\"")
expect_has("R/ui_helpers.R", "`aria-hidden` = \"true\"")
expect_has("R/ui_helpers.R", "aria-pressed")
expect_has("R/pages/profile.R", "<a class=\"pf-card\"")
expect_has("R/pages/profile.R", "pf-standout-link")
expect_has("R/charts.R", "echarts4r::e_aria(enabled = TRUE")
expect_has("www/app.js", "event.key === 'Escape'")
expect_has("www/app.js", "aria-current")
expect_has("www/app.js", "aria-hidden")
expect_has("www/app.js", "aria-pressed")
expect_has("www/app.js", "sidebar.setAttribute('inert', '')")
expect_has("www/app.js", "window.matchMedia('(max-width: 900px)')")
expect_has("www/app.js", "window.addEventListener('resize', eagSyncNavA11y)")
expect_absent("www/app.js", "event.target.closest && event.target.closest('.nav-chapter')")
expect_has("www/style.css", "@media (max-width: 600px)")
expect_has("www/style.css", ".nav-overlay")
expect_has("www/style.css", ".hdr-badge-stale")

for (path in c("ui.R", "R/charts.R", "R/pages/profile.R", "www/app.js", "www/style.css")) {
  expect_absent(path, "fonts.googleapis.com")
  expect_absent(path, "ipapi.co")
}

cat("ACCESSIBILITY CHECK OK\n")
