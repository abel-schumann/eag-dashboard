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
      about_panel("Provenance", "Where the data come from",
        p("This dashboard presents a selection of indicators from the OECD's annual ",
          ext_link(EAG_URL, tags$em("Education at a Glance")),
          ". Every figure is drawn from the ",
          ext_link(DATA_EXPLORER_URL, "OECD Data Explorer"),
          ", the database behind the publication (agency ", tags$code("OECD.EDU.IMEP"), ")."),
        p("The data are updated weekly from the Data Explorer. Values may differ from the printed
           edition of Education at a Glance where data have been revised since publication."),
        p("Data status: ", tags$b(health$status), ". Last successful update: ",
          health$last_success %||% "not recorded", "."),
        p("Each chart's source line links to the dataset in the OECD Data Explorer, opened on the chart's
           selection. The ", tags$b("ⓘ Source"), " button lists the dataset and filters behind the chart,
           any flags attached to the observations (such as breaks in series, estimates or provisional
           values), and a download of the underlying data.")),

      methodology_notes(disclaimers = TRUE),

      about_panel("Reading the charts", "How to read what you see",
        tags$ul(class = "about-list",
          tags$li(tags$b("Selected and comparison countries. "), "The country chosen in the top bar is shown in ",
            tags$span(style = "color:#E87722;font-weight:700", "orange"),
            " in every chart, and an optional comparison country in ",
            tags$span(style = "color:#00877A;font-weight:700", "teal"),
            ". OECD, EU and G20 averages appear in dark blue, ranked alongside the countries."),
          tags$li(tags$b("Reference years. "), "Countries report data for different years, so one chart
            can combine several reference years. Each bar's tooltip shows its year. OECD and EU averages
            are shown when their reference year matches that of most countries in the chart."),
          tags$li(tags$b("Missing data. "), "Not every country reports every indicator. A country
            missing from a chart has no data for it; this does not mean a value of zero."),
          tags$li(tags$b("Published values. "), "All values are those published by the OECD; the
            dashboard does not calculate its own indicators or averages."),
          tags$li(tags$b("OECD average. "), "The OECD average is the unweighted mean of the values
            of OECD countries with available data, as published by the OECD."))),

      about_panel("Reuse", "Downloads, links and citation",
        tags$ul(class = "about-list",
          tags$li(tags$b("Charts: "), "every chart can be downloaded as an image (PNG) or as the
            plotted values (CSV); the ⓘ Source button provides the underlying data."),
          tags$li(tags$b("Country brief: "), "the country profile can be downloaded as a PDF with the
            headline indicators, their reference years and the OECD averages."),
          tags$li(tags$b("Links: "), "the web address always records the current page and country
            selection, so any view can be bookmarked or shared."),
          tags$li(tags$b("Citing: "), "cite the data as OECD, ", tags$em("Education at a Glance", .noWS = "outside"),
            ", OECD Data Explorer, naming the dataset shown in the chart's source line, and the
            publication as OECD, ", tags$em("Education at a Glance", .noWS = "outside"), ", OECD Publishing, Paris.")),
        p(class = "about-foot",
          "Publication: ",
          ext_link(EAG_URL, "Education at a Glance"),
          " · Data: ",
          ext_link(DATA_EXPLORER_URL, "OECD Data Explorer")))
    )
  }

  PAGES[["about"]] <<- list(
    title = "About and methodology",
    subtitle = paste("Where the data come from, how to read the charts,",
      "and how to download, share and cite the material."),
    ui = ui, server = NULL
  )
})
