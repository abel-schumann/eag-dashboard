# ui.R — app shell mirroring index.html: header, control bar, sidebar, main area.
# global.R has already loaded (catalog, NAV, helpers).

.country_opts <- function(include_none = FALSE) {
  ch <- country_choices()              # named vector: names = labels, values = codes
  opts <- Map(function(code, lab) tags$option(value = code, lab),
              unname(ch), names(ch))
  opts <- c(list(tags$option(value = "", selected = "selected",
    if (include_none) "— none —" else "— Select a country —")), opts)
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
    tags$a(class = "hdr-logo", href = "https://www.oecd.org", target = "_blank", rel = "noopener",
      tags$img(src = "oecd-logo.png", alt = "OECD — Better policies for better lives",
               width = "109", height = "40")),
    div(class = "hdr-sep", `aria-hidden` = "true"),
    div(class = "hdr-brand",
      div(class = "hdr-pub", "Education at a Glance"),
      div(class = "hdr-tag", "Interactive data dashboard")),
    div(class = "hdr-right",
      tags$a(class = "hdr-link", href = EAG_URL, target = "_blank", rel = "noopener",
             "Publication ↗"),
      tags$a(class = "hdr-link", href = DATA_EXPLORER_URL, target = "_blank", rel = "noopener",
             "OECD Data Explorer ↗"))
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
        "Both are highlighted in every chart; see them side by side in the country profile")
  ),

  # ── Shell: sidebar + main ──
  div(class = "shell",
    build_sidebar(),
    tags$div(id = "navOverlay", class = "nav-overlay", `aria-hidden` = "true"),
    tags$main(class = "main", id = "main", tabindex = "-1",
      uiOutput("page"),
      tags$footer(class = "main-ftr",
        div(class = "mf-brand", paste0("© OECD ", format(Sys.Date(), "%Y"),
                                       " · Education at a Glance — interactive data dashboard")),
        div(class = "mf-note",
          "All figures come from the ",
          ext_link(DATA_EXPLORER_URL, "OECD Data Explorer"),
          " and are updated weekly. The dashboard presents a selection of indicators; many more are available in the Data Explorer and in ",
          ext_link(EAG_URL, tags$em("Education at a Glance")),
          ". Values may differ from the printed edition where data have been revised."))
    )
  )
)
