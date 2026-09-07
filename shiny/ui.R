# ui.R — app shell mirroring index.html: header, control bar, sidebar, main area.
# global.R has already loaded (catalog, NAV, helpers).

.country_opts <- function(include_none = FALSE) {
  ch <- country_choices()              # named vector: names = labels, values = codes
  opts <- Map(function(code, lab) tags$option(value = code,
                selected = if (!include_none && code == "DEU") "selected" else NULL, lab),
              unname(ch), names(ch))
  if (include_none) opts <- c(list(tags$option(value = "", "— none —")), opts)
  opts
}

fluidPage(
  title = "Education at a Glance — OECD Interactive Dashboard",
  tags$head(
    tags$meta(name = "viewport", content = "width=device-width, initial-scale=1"),
    tags$meta(name = "robots", content = "noindex, nofollow"),
    tags$link(rel = "stylesheet", href = paste0("style.css?v=", ASSET_V)),
    tags$script(src = paste0("app.js?v=", ASSET_V))
  ),

  # ── Header ──
  tags$header(class = "hdr",
    tags$button(type = "button", class = "hdr-menu", id = "btnMenu",
      `aria-label` = "Open navigation", `aria-controls` = "nav", `aria-expanded` = "false",
      HTML("&#9776;")),
    div(class = "hdr-brand",
      div(class = "hdr-pub", "Education at a Glance"),
      div(class = "hdr-tag", "Interactive Data Dashboard")),
    div(class = "hdr-right",
      span(class = "hdr-src", "OECD Data Explorer · SDMX API"))
  ),

  # ── Control bar: highlight + compare country selects ──
  div(class = "cbar", role = "group", `aria-label` = "Country selections",
    div(class = "cbar-ctl cbar-highlight",
      tags$label(class = "cbar-label", `for` = "selCountry",
        span(class = "cbar-dot cbar-dot-hl"), "Highlight country"),
      tags$select(id = "selCountry", class = "cbar-select",
        onchange = "Shiny.setInputValue('country', this.value, {priority:'event'})",
        .country_opts())),
    div(class = "cbar-ctl cbar-compare",
      tags$label(class = "cbar-label", `for` = "selCompare",
        span(class = "cbar-dot cbar-dot-cmp"), "Compare with"),
      tags$select(id = "selCompare", class = "cbar-select",
        onchange = "Shiny.setInputValue('compare', this.value, {priority:'event'})",
        .country_opts(include_none = TRUE))),
    div(class = "cbar-hint",
        "Both highlighted in every chart · see them side by side on the Country Profile")
  ),

  # ── Shell: sidebar + main ──
  div(class = "shell",
    build_sidebar(),
    tags$div(id = "navOverlay", class = "nav-overlay", `aria-hidden` = "true"),
    tags$main(class = "main", id = "main", tabindex = "-1",
      uiOutput("page"),
      tags$footer(class = "main-ftr",
        div(class = "mf-brand", "OECD · Education at a Glance — Interactive Dashboard"),
        div(class = "mf-note", HTML(paste0(
          "All figures come from the ",
          "<a href='https://data-explorer.oecd.org' target='_blank' rel='noopener'>OECD Data Explorer</a>",
          " (SDMX API, agency OECD.EDU.IMEP), with a weekly refresh schedule. This dashboard presents a selection of data; more is available in the Data Explorer and the annual ",
          "<em>Education at a Glance</em> publication; values may differ from the printed ",
          "edition where data have been revised."))))
    )
  )
)
