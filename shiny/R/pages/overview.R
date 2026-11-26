# Overview page — hero stats + featured charts. Reference implementation for the
# page-module contract (see R/ui_helpers.R).
#
# A page module appends to PAGES:
#   PAGES[["id"]] <- list(
#     title, subtitle,
#     ui     = function() tagList(...panels...),   # inner content only
#     server = function(input, output, session, rv) { output$<id> <- renderChart({...}) }
#   )
# Charts read rv$country / rv$country2 and so re-render on any selection change.

local({

  # A question chip opens a page, optionally scrolled to the chart that answers it.
  qchip <- function(q, pg, chart = NULL) tags$button(class = "qchip",
    onclick = if (is.null(chart)) sprintf("eagGoPage('%s')", pg) else sprintf("eagGoPage('%s', null, '%s')", pg, chart), q)
  link <- function(url, label) ext_link(url, label)
  recolor <- "function(el){if(window.eagApplyOverviewHighlight)window.eagApplyOverviewHighlight(el);}"

  ui <- function() {
    tagList(
      div(class = "qchips",
        span(class = "qc-lead", "I want to know…"),
        qchip("How educated are adults?", "A1"),
        qchip("Do tertiary graduates earn more?", "A4"),
        qchip("How many young people are NEET?", "A2"),
        qchip("How much do countries invest per student?", "C1"),
        qchip("Who pays for education?", "C1", "ch_c1_fund"),
        qchip("How much do teachers earn?", "D3"),
        qchip("How big are classes?", "D1"),
        qchip("What do students study?", "B4"),
        qchip("How many students study abroad?", "B5"),
        qchip("How much time do students spend in class?", "D5"),
        qchip("At what age do students start each school level?", "D6")
      ),
      p(class = "stat-lead", "Key figures for ", hl_name("the OECD average (select a country above to see its figures)")),
      div(class = "stat-row",
        stat_card("st_tert", "Tertiary attainment", "Share of 25-34 year-olds with a tertiary qualification", "#0070CC", "A1"),
        stat_card("st_neet", "NEET rate", "Share of 18-24 year-olds not in employment, education or training", "#00877A", "A2"),
        stat_card("st_exp", "Expenditure per student", "USD converted using PPPs, primary to tertiary education", "#C8A227", "C1"),
        stat_card("st_sal", "Teachers' actual salaries", "USD converted using PPPs, lower secondary general education", "#8C6BB1", "D3")
      ),
      div(class = "panel-grid grid-3",
        panel("ch_ov_tert", "Tertiary attainment of young adults", kicker = "Educational attainment",
              note = "Share of 25-34 year-olds with a tertiary qualification (%)", source = SRC, height = 1000),
        panel("ch_ov_exp", "Expenditure per student", kicker = "Financial resources",
              note = "Annual expenditure on educational institutions per full-time equivalent student, primary to tertiary education, in USD converted using PPPs",
              source = SRC, height = 1000),
        panel("ch_ov_mob", "International students", kicker = "Student mobility",
              note = "International students as a share of all students enrolled at the selected level of tertiary education (%)",
              source = SRC, height = 1000,
              controls = pbtn_group("ov-mob-lev", list(c("ISCED11_6", "Bachelor's"),
                c("ISCED11_7", "Master's"), c("ISCED11_8", "Doctoral")), "ISCED11_6"))
      )
    )
  }

  server <- function(input, output, session, rv) {

    # Key figures show the selected country, or the OECD average when none is selected.
    stat_area <- function() if (is_country(rv$country)) rv$country else "OECD"

    observe({
      session$sendCustomMessage("overviewHighlight", list(
        country = area_label(rv$country), compare = if (is.null(rv$country2)) "" else area_label(rv$country2),
        averages = unname(vapply(AVG_CODES, area_label, character(1))),
        highlightColor = HL_COLOR, compareColor = CMP_COLOR, averageColor = AVG_COLOR,
        barColor = BAR_COLOR, axisColor = AXIS_COLOR))
    })

    # Featured bars re-colour in the browser when the country changes (app.js), so they
    # read the selection with isolate() and are not rebuilt.
    tert_rows <- reactive({
      fetch_data("attainment",
                 list(SEX = "_T", AGE = "Y25T34", ATTAINMENT_LEV = "ISCED11A_5T8"),
                 start = "2015")
    })

    output$ch_ov_tert <- renderChart({
      lat <- latest_by_area(fetch_data("attainment",
        list(SEX = "_T", AGE = "Y25T34", ATTAINMENT_LEV = "ISCED11A_5T8"), start = "2015"))
      barH(lat, list(unit = "%", max = 100), country = isolate(rv$country), country2 = isolate(rv$country2)) |>
        htmlwidgets::onRender(recolor)
    })

    output$st_tert <- renderStat({
      lat <- latest_by_area(tert_rows())
      v <- lba_value(lat, stat_area()); if (is.na(v)) "—" else paste0(fmt(v, 1), " % (", lba_year(lat, stat_area()), ")")
    })

    exp_filters <- list(EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU",
                        EXPENDITURE_TYPE = "DIR_EXP", PRICE_BASE = "V", UNIT_MEASURE = "USD_PPP_ST")
    exp_rows <- reactive(fetch_data("exp_per_student", exp_filters, start = "2015"))

    output$ch_ov_exp <- renderChart({
      lat <- latest_by_area(fetch_data("exp_per_student", exp_filters, start = "2015"))
      barH(lat, list(unit = "USD", decimals = 0), country = isolate(rv$country), country2 = isolate(rv$country2)) |>
        htmlwidgets::onRender(recolor)
    })

    output$st_exp <- renderStat({
      lat <- latest_by_area(exp_rows())
      v <- lba_value(lat, stat_area()); if (is.na(v)) "—" else paste0(fmt(v, 0), " (", lba_year(lat, stat_area()), ")")
    })

    # International students by level of tertiary education (no all-tertiary aggregate
    # is published for this measure).
    output$ch_ov_mob <- renderChart({
      lev <- input[["ov-mob-lev"]] %||% "ISCED11_6"
      lat <- latest_by_area(fetch_data("mobile_share",
        list(EDUCATION_LEV = lev, MEASURE = "ENRL", SEX = "_T"), start = "2015"))
      barH(lat, list(unit = "%", decimals = 1), country = isolate(rv$country), country2 = isolate(rv$country2)) |>
        htmlwidgets::onRender(recolor)
    })

    # NEET + salary hero stats (all-areas queries so the snapshot covers every country;
    # A2 / D3 reuse the same queries).
    output$st_neet <- renderStat({
      rows <- fetch_data("neet",
        list(SEX = "_T", AGE = "Y18T24", ATTAINMENT_LEV = "_T",
             EDU_STATUS = "NED", LABOUR_FORCE_STATUS = "NE"), start = "2015")
      lat <- latest_by_area(rows)
      v <- lba_value(lat, stat_area()); if (is.na(v)) "—" else paste0(fmt(v, 1), " % (", lba_year(lat, stat_area()), ")")
    })

    output$st_sal <- renderStat({
      rows <- fetch_data("sal_actual",
        list(UNIT_MEASURE = "USD_PPP",
             EDUCATION_LEV = "ISCED11_24", AGE = "Y25T64", SEX = "_T"), start = "2015")
      lat <- latest_by_area(rows)
      v <- lba_value(lat, stat_area()); if (is.na(v)) "—" else paste0(fmt(v, 0), " (", lba_year(lat, stat_area()), ")")
    })
  }

  PAGES[["overview"]] <<- list(
    title = "Education at a Glance",
    subtitle = tagList(
      "Explore key indicators from the OECD’s annual ",
      link(EAG_URL, tags$em("Education at a Glance")),
      " — on who participates in education, what it delivers, how much countries invest and who teaches. ",
      "Choose a country in the bar above to highlight it in every chart, and browse the indicators by chapter in the menu. ",
      "This dashboard presents a selection of the data: the full set is available in the publication and in the ",
      link(DATA_EXPLORER_URL, "OECD Data Explorer"), "."),
    ui = ui, server = server
  )
})
