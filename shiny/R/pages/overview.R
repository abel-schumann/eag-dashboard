# Overview page — hero stats + featured charts. Reference implementation for the
# page-module contract (see R/ui_helpers.R). Port of js/pages/overview.js.
#
# A page module appends to PAGES:
#   PAGES[["id"]] <- list(
#     title, subtitle,
#     ui     = function() tagList(...panels...),   # inner content only
#     server = function(input, output, session, rv) { output$<id> <- renderChart({...}) }
#   )
# Charts read rv$country / rv$country2 and so re-render on any selection change.

local({

  qchip <- function(q, pg) tags$button(class = "qchip", onclick = sprintf("eagGoPage('%s')", pg), q)

  ui <- function() {
    tagList(
      div(class = "qchips",
        span(class = "qc-lead", "I want to know…"),
        qchip("How educated are adults?", "A1"),
        qchip("Do graduates earn more?", "A4"),
        qchip("How many young people are NEET?", "A2"),
        qchip("What does a student cost?", "C1"),
        qchip("Who pays for education?", "C3"),
        qchip("How much do teachers earn?", "D3"),
        qchip("How big are classes?", "D1"),
        qchip("What do students study?", "B4"),
        qchip("How international are universities?", "B5"),
        qchip("How long is the school year?", "D6")
      ),
      div(class = "stat-row",
        stat_card("st_tert", "Tertiary attainment", "of 25-34 year-olds, highlight country", "#0070CC", "A1"),
        stat_card("st_neet", "NEET rate", "18-24 year-olds not in employment, education or training", "#00877A", "A2"),
        stat_card("st_exp", "Spending per student", "USD PPP, primary to tertiary", "#C8A227", "C1"),
        stat_card("st_sal", "Teacher salary", "actual, lower secondary, USD PPP", "#8C6BB1", "D3")
      ),
      div(class = "panel-grid",
        panel("ch_ov_tert", "Tertiary attainment of young adults", kicker = "Outcomes",
              note = "25-34 year-olds with a tertiary qualification, %", source = SRC, height = 1000),
        panel("ch_ov_exp", "Annual expenditure per student", kicker = "Finance",
              note = "USD PPP per full-time-equivalent student, primary to tertiary", source = SRC, height = 1000)
      ),
      panel("ch_ov_trend", "Young people outside employment, education or training", kicker = "Transition to work",
            note = "18–24 year-olds, % — highlight country vs OECD and EU averages",
            source = SRC, height = 340)
    )
  }

  server <- function(input, output, session, rv) {

    observe({
      session$sendCustomMessage("overviewHighlight", list(
        country = area_label(rv$country), compare = if (is.null(rv$country2)) "" else area_label(rv$country2),
        averages = unname(vapply(AVG_CODES, area_label, character(1))),
        highlightColor = HL_COLOR, compareColor = CMP_COLOR, averageColor = AVG_COLOR,
        barColor = BAR_COLOR, axisColor = AXIS_COLOR))
    })

    # Featured bar: tertiary attainment, latest per country.
    tert_rows <- reactive({
      fetch_data("attainment",
                 list(SEX = "_T", AGE = "Y25T34", ATTAINMENT_LEV = "ISCED11A_5T8"),
                 start = "2015")
    })

    output$ch_ov_tert <- renderChart({
      lat <- latest_by_area(fetch_data("attainment",
        list(SEX = "_T", AGE = "Y25T34", ATTAINMENT_LEV = "ISCED11A_5T8"), start = "2015"))
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year,
                          stringsAsFactors = FALSE)
      barH(items, list(unit = "%", max = 100), country = isolate(rv$country), country2 = isolate(rv$country2)) |>
        htmlwidgets::onRender("function(el){if(window.eagApplyOverviewHighlight)window.eagApplyOverviewHighlight(el);}")
    })

    output$st_tert <- renderStat({
      lat <- latest_by_area(tert_rows())
      v <- lba_value(lat, rv$country); if (is.na(v)) "—" else paste0(fmt(v, 1), " % (", lba_year(lat, rv$country), ")")
    })

    # Featured bar: spending per student.
    exp_rows <- reactive({
      fetch_data("exp_per_student",
        list(EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU",
             EXPENDITURE_TYPE = "DIR_EXP", PRICE_BASE = "V", UNIT_MEASURE = "USD_PPP_ST"),
        start = "2015")
    })

    output$ch_ov_exp <- renderChart({
      lat <- latest_by_area(fetch_data("exp_per_student",
        list(EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU",
          EXPENDITURE_TYPE = "DIR_EXP", PRICE_BASE = "V", UNIT_MEASURE = "USD_PPP_ST"), start = "2015"))
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year,
                          stringsAsFactors = FALSE)
      barH(items, list(unit = "USD", decimals = 0), country = isolate(rv$country), country2 = isolate(rv$country2)) |>
        htmlwidgets::onRender("function(el){if(window.eagApplyOverviewHighlight)window.eagApplyOverviewHighlight(el);}")
    })

    output$st_exp <- renderStat({
      lat <- latest_by_area(exp_rows())
      v <- lba_value(lat, rv$country); if (is.na(v)) "—" else paste0(fmt(v, 0), " (", lba_year(lat, rv$country), ")")
    })

    # Trend line: highlight vs compare vs OECD/EU.
    output$ch_ov_trend <- renderChart({
      co <- rv$country; cc <- rv$country2
      rows <- fetch_data("neet",
        list(SEX = "_T", AGE = "Y18T24", ATTAINMENT_LEV = "_T",
             EDU_STATUS = "NED", LABOUR_FORCE_STATUS = "NE"), start = "2000")
      mine <- by_year(rows, co); oecd <- by_year(rows, "OECD"); eu <- by_year(rows, "EU25")
      cmp  <- if (!is.null(cc) && cc != co) by_year(rows, cc) else NULL
      years <- sort(unique(c(mine$years, oecd$years, eu$years, if (!is.null(cmp)) cmp$years)))
      pick <- function(s) s$values[match(years, s$years)]
      series <- list(list(label = area_label(co), data = pick(mine), color = HL_COLOR))
      if (!is.null(cmp) && length(cmp$years))
        series <- c(series, list(list(label = area_label(cc), data = pick(cmp), color = CMP_COLOR)))
      series <- c(series,
        list(list(label = "OECD average", data = pick(oecd), color = "#003865"),
             list(label = "EU average",   data = pick(eu),   color = "#9DC3E6")))
      lineChart(years, series, list(unit = "%"))
    })

    # NEET + salary hero stats (all-areas queries so the snapshot covers every country;
    # A2 / D3 reuse the same queries, so these are free after the first page).
    output$st_neet <- renderStat({
      rows <- fetch_data("neet",
        list(SEX = "_T", AGE = "Y18T24", ATTAINMENT_LEV = "_T",
             EDU_STATUS = "NED", LABOUR_FORCE_STATUS = "NE"), start = "2015")
      lat <- latest_by_area(rows)
      v <- lba_value(lat, rv$country); if (is.na(v)) "—" else paste0(fmt(v, 1), " % (", lba_year(lat, rv$country), ")")
    })

    output$st_sal <- renderStat({
      rows <- fetch_data("sal_actual",
        list(UNIT_MEASURE = "USD_PPP",
             EDUCATION_LEV = "ISCED11_24", AGE = "Y25T64", SEX = "_T"), start = "2015")
      lat <- latest_by_area(rows)
      v <- lba_value(lat, rv$country); if (is.na(v)) "—" else paste0(fmt(v, 0), " (", lba_year(lat, rv$country), ")")
    })
  }

  PAGES[["overview"]] <<- list(
    title = "Education at a Glance",
    subtitle = paste("Interactive companion to the OECD’s annual compendium of education statistics.",
      "This dashboard presents a selection of EAG data. More indicators are available in Education at a Glance and the OECD Data Explorer. Pick a highlight country above;",
      "browse indicators by chapter in the sidebar."),
    ui = ui, server = server
  )
})
