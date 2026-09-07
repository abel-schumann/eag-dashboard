# About & Methodology — a static page: what this dashboard is, where the data comes
# from, how fresh it is, how to read the charts, and how to reuse/cite the material.
# No server function: everything here is prose.

local({

  about_panel <- function(kicker, title, ...) {
    div(class = "panel",
      div(class = "panel-head", div(
        div(class = "panel-kicker", kicker),
        h3(class = "panel-title", title))),
      div(class = "panel-body", div(class = "about-body", ...)))
  }

  ui <- function() {
    health <- snapshot_status(validate = FALSE)
    tagList(
      about_panel("Provenance", "Where the data comes from",
        p("Every figure is drawn from the ",
          tags$a(href = "https://data-explorer.oecd.org", target = "_blank", rel = "noopener",
                 "OECD Data Explorer"),
          " (SDMX API, agency ", tags$code("OECD.EDU.IMEP"), ") — the same database behind the
           OECD's annual ", tags$em("Education at a Glance"), " (EAG) publication. This site is an
           unofficial interactive companion to EAG, not an OECD product."),
        p("The dashboard serves a local snapshot. A separate worker is scheduled to refresh it weekly;
           failed refreshes leave the previous snapshot available. Values may differ from the printed
           EAG edition, and are not guaranteed to be newer."),
        p("Snapshot status: ", tags$b(health$status), ". Last recorded successful refresh: ",
          health$last_success %||% "not recorded", ". This is a fetch date, not an observation year."),
        p("Each chart panel's ", tags$b("ⓘ Source"), " button shows exactly which dataset and filter
           selections produced that chart, any quality flags the OECD attaches to the observations
           (breaks in series, estimates, provisional values), and links to the same dataset in the
           OECD Data Explorer — alongside a download of the underlying rows.")),

      methodology_notes(disclaimers = TRUE),

      about_panel("Reading the charts", "How to read what you see",
        tags$ul(class = "about-list",
          tags$li(tags$b("Highlight & compare countries. "), "The country picked in the top bar is ",
            tags$span(style = "color:#E87722;font-weight:700", "orange"),
            " in every chart; an optional second country is ",
            tags$span(style = "color:#00877A;font-weight:700", "teal"),
            ". OECD / EU / G20 averages appear in dark blue, ordered by value alongside countries."),
          tags$li(tags$b("Reference years differ by country. "), "Countries report at different
            times, so one ranking can mix years — each bar's tooltip shows the year behind it."),
          tags$li(tags$b("Comparable average years. "), "In country-comparison charts, OECD and EU averages are shown only when their reference year matches the most common year among the plotted country observations. Ties use the newer year. Every displayed component of a grouped or stacked average must match."),
          tags$li(tags$b("Missing bars are missing data. "), "Not every country reports every
            indicator; absence from a chart means no comparable data, not a zero. Complete
            distributions use same-year components and exclude invalid shares or totals more
            than 0.2 percentage points from 100, without rescaling published numbers. Published
            aggregate components can have different coverage and may therefore be omitted.
            Raw source observations remain available in the Source download."),
          tags$li(tags$b("Profile rankings cover reporting countries. "), "These can include
            non-OECD countries. Each country contributes its latest available observation;
            reference years may differ. Profile sparklines share a calendar-year axis."),
          tags$li(tags$b("Averages are OECD calculations. "), "The OECD average is the average of
            member-country values with equal weight per country, as published by the OECD."))),

      about_panel("Reuse", "Downloads, links and citation",
        tags$ul(class = "about-list",
          tags$li(tags$b("Charts: "), "every panel exports the image (PNG button), the plotted
            values (CSV button), and the raw underlying rows (ⓘ Source)."),
          tags$li(tags$b("Country brief: "), "the Country Profile page downloads a PDF report —
            executive summary, report card, indicator cards and narrative."),
          tags$li(tags$b("Links are views: "), "the URL always encodes the current page and country
            selection, so any view can be bookmarked or shared as seen."),
          tags$li(tags$b("Citing: "), "cite the underlying data as “OECD Data Explorer,
            https://data-explorer.oecd.org (agency OECD.EDU.IMEP)” with the dataset named in the
            panel's ⓘ Source view; cite the publication as OECD, ", tags$em("Education at a Glance"),
            " (annual). This dashboard is an unofficial companion and should not be cited as an
            OECD source.")),
        p(class = "about-foot",
          "Publication: ",
          tags$a(href = "https://www.oecd.org/education/education-at-a-glance/",
                 target = "_blank", rel = "noopener", "oecd.org/education/education-at-a-glance"),
          " · Data: ",
          tags$a(href = "https://data-explorer.oecd.org", target = "_blank", rel = "noopener",
                 "data-explorer.oecd.org")))
    )
  }

  PAGES[["about"]] <<- list(
    title = "About & Methodology",
    subtitle = paste("What this dashboard is, where its numbers come from, how fresh they are,",
      "and how to read and reuse them."),
    ui = ui, server = NULL
  )
})
