# server.R — reactive state, URL routing, and page lifecycle.
# State (page / highlight country / compare country) lives in `rv`. Each page module
# in PAGES registers its chart outputs once here; they read `rv` and so re-render
# automatically whenever the country or compare selection changes.

function(input, output, session) {

  configured_country <- toupper(trimws(Sys.getenv("EAG_DEFAULT_COUNTRY", unset = "")))
  if (!is_country(configured_country) || is.null(AREA_NAMES[[configured_country]]))
    configured_country <- ""
  rv <- reactiveValues(page = "overview", country = configured_country, country2 = NULL)

  # ── initialise from the URL query string (?page=&country=&compare=) ──
  observe({
    q <- parseQueryString(session$clientData$url_search)
    isolate({
      if (!is.null(q$country) && (identical(q$country, "") ||
          (is_country(q$country) && !is.null(AREA_NAMES[[q$country]]))))
        rv$country <- q$country
      if (!is.null(q$compare) && is_country(q$compare) && !is.null(AREA_NAMES[[q$compare]]))
        rv$country2 <- q$compare
      page <- q$page
      if (!is.null(page) && page %in% names(PAGE_ALIASES)) page <- PAGE_ALIASES[[page]]
      if (!is.null(page) && !is.null(PAGES[[page]]))
        rv$page <- page
      session$sendCustomMessage("initSelects",
        list(country = rv$country, compare = rv$country2 %||% ""))
      session$sendCustomMessage("setActive", rv$page)
    })
  })

  # ── control-bar + nav inputs feed the state ──
  observeEvent(input$country, {
    if (identical(input$country, "") ||
        (is_country(input$country) && !is.null(AREA_NAMES[[input$country]])))
      rv$country <- input$country
  })
  # ignoreInit: the native select is populated from the URL via JS (no change event),
  # so without this the initial NULL would clobber a URL-supplied compare country.
  observeEvent(input$compare, {
    cc <- input$compare
    rv$country2 <- if (is_country(cc)) cc else NULL
  }, ignoreNULL = FALSE, ignoreInit = TRUE)
  observeEvent(input$nav_click, {
    if (!is.null(PAGES[[input$nav_click]])) rv$page <- input$nav_click
  })

  # ── keep the URL shareable + the sidebar highlight in sync ──
  observeEvent(rv$page, session$sendCustomMessage("setActive", rv$page))
  observe({
    qs <- paste0("?page=", rv$page, "&country=", rv$country,
                 if (!is.null(rv$country2)) paste0("&compare=", rv$country2))
    updateQueryString(qs, mode = "replace")
    # keep the browser tab title in step with the page
    ttl <- if (rv$page == "overview") "Education at a Glance — OECD Interactive Dashboard"
           else paste0(PAGES[[rv$page]]$title, " · Education at a Glance")
    session$sendCustomMessage("setTitle", ttl)
  })

  # ── main content: header + page body + prev/next, keyed on the current page ──
  output$page <- renderUI({
    id <- rv$page
    pg <- PAGES[[id]]
    if (is.null(pg)) return(div(class = "err", paste("Unknown page:", id)))
    tagList(page_header(id, pg), pg$ui(), foot_nav(id))
  })

  # ── "About this data": per-panel provenance modal (queries recorded by renderChart) ──
  observeEvent(input$provenance_open, {
    qs <- session$userData$provenance[[input$provenance_open]]
    showModal(modalDialog(
      title = "About this data",
      provenance_ui(qs, session),
      size = "l", easyClose = TRUE, footer = modalButton("Close")))
  })

  # ── register every page's outputs once; only the visible page computes ──
  for (id in names(PAGES)) {
    pg <- PAGES[[id]]
    if (!is.null(pg$server)) pg$server(input, output, session, rv)
  }
}
