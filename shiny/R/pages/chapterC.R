# Chapter C — Financial resources invested in education.

SOURCE_BUTTONS <- function(id) pbtn_group(id, list(c("_T", "All sources"), c("S13", "Public sources")), "_T")
USD_NOTE <- "in USD converted using PPPs"

# Expenditure on educational institutions per full-time equivalent student at one level.
per_student <- function(level, source = "_T", unit = "USD_PPP_ST") {
  latest_by_area(fetch_data("exp_per_student", list(
    EDUCATION_LEV = level, EXP_SOURCE = source, EXP_DESTINATION = "INST_EDU",
    EXPENDITURE_TYPE = "DIR_EXP", PRICE_BASE = if (unit == "USD_PPP_ST") "V" else "_Z",
    UNIT_MEASURE = unit), start = "2015"))
}

# Government, private and international shares of expenditure on institutions (after
# transfers); one common reference year per country.
funding_chart <- function(level, rv) {
  base <- list(EDUCATION_LEV = level, EXP_DESTINATION = "INST_EDU",
               UNIT_MEASURE = "PT_EXP", PRICE_BASE = "_Z", Q_SHEET = "SOURCE")
  r_gov <- fetch_data("fund_source", c(base, list(EXP_SOURCE = "S13")),         start = "2015")
  r_pri <- fetch_data("fund_source", c(base, list(EXP_SOURCE = "S1D_NON_EDU")), start = "2015")
  r_int <- fetch_data("fund_source", c(base, list(EXP_SOURCE = "S2")),          start = "2015")
  parts <- common_latest(list(r_gov, r_pri, r_int))
  m_gov <- parts[[1]]; m_pri <- parts[[2]]; m_int <- parts[[3]]
  all_codes <- unique(c(m_gov$code, m_pri$code, m_int$code))
  sorted <- sort_items(data.frame(code = all_codes, value = lba_pick(m_gov, all_codes), stringsAsFactors = FALSE))
  labels <- vapply(sorted$code, area_label, character(1))
  stackedH(labels, list(
    list(label = "Government",    data = lba_pick(m_gov, sorted$code), color = PALETTE[1], years = lba_years(m_gov, sorted$code)),
    list(label = "Private",       data = lba_pick(m_pri, sorted$code), color = PALETTE[2], years = lba_years(m_pri, sorted$code)),
    list(label = "International", data = lba_pick(m_int, sorted$code), color = PALETTE[4], years = lba_years(m_int, sorted$code))
  ), list(unit = "%", max = 100), country = rv$country, country2 = rv$country2)
}
FUNDING_NOTE <- "Distribution of expenditure on educational institutions by final source of funds, after transfers between government and private sources (%)"

# Trend in expenditure on institutions as a share of GDP (finance full dataset, which
# carries the latest years).
gdp_trend <- function(level, rv) {
  co <- rv$country; cc <- rv$country2
  rows <- fetch_data("exp_full", list(MEASURE = "EXP", EDUCATION_LEV = level, EXP_SOURCE = "_T",
    EXP_DESTINATION = "INST_EDU", EXPENDITURE_TYPE = "DIR_EXP", PRICE_BASE = "_Z",
    UNIT_MEASURE = "PT_B1GQ", Q_SHEET = "SOURCE"), start = "2005")
  mine <- by_year(rows, co); oecd <- by_year(rows, "OECD")
  cmp  <- if (!is.null(cc) && cc != co) by_year(rows, cc) else NULL
  years <- sort(unique(c(mine$years, oecd$years, if (!is.null(cmp)) cmp$years)))
  pick <- function(s) s$values[match(years, s$years)]
  series <- list(list(label = area_label(co), data = pick(mine), color = HL_COLOR))
  if (!is.null(cmp) && length(cmp$years))
    series <- c(series, list(list(label = area_label(cc), data = pick(cmp), color = CMP_COLOR)))
  series <- c(series, list(list(label = "OECD average", data = pick(oecd), color = "#003865")))
  lineChart(years, series, list(unit = "%", decimals = 2))
}

# ── C1: Key finance indicators ───────────────────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_c1_usd", "Expenditure per student",
          kicker = "Expenditure per student",
          note = paste("Annual expenditure on educational institutions per full-time equivalent student, primary to tertiary education,",
                       paste0(USD_NOTE, ", from all sources or from public sources only")),
          source = paste0(SRC, " — expenditure per student"), height = 1000,
          controls = SOURCE_BUTTONS("c1-usd-src")),
        panel("ch_c1_gdp", "Expenditure on education as a share of GDP",
          kicker = "Share of GDP",
          note = "Expenditure on educational institutions as a share of GDP, primary to tertiary education, from all sources or from public sources only (%)",
          source = paste0(SRC, " — expenditure as a share of GDP"), height = 1000,
          controls = SOURCE_BUTTONS("c1-gdp-src"))
      ),
      panel("ch_c1_trend", "Trends in expenditure on education as a share of GDP",
        kicker = "Trend",
        note = tagList("Expenditure on educational institutions from all sources as a share of GDP, primary to tertiary education: ",
                       countries_and_oecd(), " (%)"),
        source = paste0(SRC, " — expenditure as a share of GDP"), height = 380),
      div(class = "panel-grid",
        panel("ch_c1_gov", "Education in government budgets",
          kicker = "Government expenditure",
          note = "Government expenditure on primary to tertiary education as a share of total general government expenditure (%)",
          source = paste0(SRC, " — share of government expenditure on education"), height = 1000),
        panel("ch_c1_fund", "Who pays for education?",
          kicker = "Sources of funding",
          note = "Distribution of expenditure on primary to tertiary educational institutions by final source of funds, after transfers between government and private sources (%)",
          source = paste0(SRC, " — sources of funding"), height = 1000)
      ),
      div(class = "panel-grid",
        panel("ch_c1_staff", "Staff compensation as a share of current expenditure",
          kicker = "Staff costs",
          note = "Compensation of teaching and non-teaching staff as a share of current expenditure on educational institutions, primary to tertiary education (%)",
          source = paste0(SRC, " — nature of expenditure"), height = 1000),
        panel("ch_c1_curcap", "Capital expenditure as a share of total expenditure",
          kicker = "Capital investment",
          note = "Capital expenditure (for example on buildings and equipment) as a share of total expenditure on educational institutions, primary to tertiary education (%)",
          source = paste0(SRC, " — nature of expenditure"), height = 1000)
      )
    )
  }

  server <- function(input, output, session, rv) {

    output$ch_c1_usd <- renderChart({
      barH(per_student("ISCED11_1T8", input[["c1-usd-src"]] %||% "_T"), list(unit = "USD", decimals = 0),
        country = rv$country, country2 = rv$country2)
    })

    output$ch_c1_gdp <- renderChart({
      src <- input[["c1-gdp-src"]] %||% "_T"
      rows <- fetch_data("exp_full", list(MEASURE = "EXP", EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = src,
        EXP_DESTINATION = "INST_EDU", EXPENDITURE_TYPE = "DIR_EXP", PRICE_BASE = "_Z",
        UNIT_MEASURE = "PT_B1GQ", Q_SHEET = "SOURCE"), start = "2015")
      barH(latest_by_area(rows), list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    output$ch_c1_trend <- renderChart(gdp_trend("ISCED11_1T8", rv))

    # gov_exp_share: all dims except EDUCATION_LEV are pinned by the flow.
    output$ch_c1_gov <- renderChart({
      rows <- fetch_data("gov_exp_share", list(EDUCATION_LEV = "ISCED11_1T8"), start = "2015")
      barH(latest_by_area(rows), list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    output$ch_c1_fund <- renderChart(funding_chart("ISCED11_1T8", rv))

    # Published shares from the finance full dataset (FIN2 "nature of expenditure" sheet).
    output$ch_c1_staff <- renderChart({
      rows <- fetch_data("exp_full", list(MEASURE = "EXP", EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = "_T",
        EXP_DESTINATION = "INST_EDU", EXPENDITURE_TYPE = "CUR_COMP", PRICE_BASE = "_Z",
        UNIT_MEASURE = "PT_EXP_CUR_EDU_INST", Q_SHEET = "NATURE"), start = "2015")
      barH(latest_by_area(rows), list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    output$ch_c1_curcap <- renderChart({
      rows <- fetch_data("exp_full", list(MEASURE = "EXP", EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = "_T",
        EXP_DESTINATION = "INST_EDU", EXPENDITURE_TYPE = "CAP", PRICE_BASE = "_Z",
        UNIT_MEASURE = "PT_EXP_EDU_INST", Q_SHEET = "NATURE"), start = "2015")
      barH(latest_by_area(rows), list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["C1"]] <<- list(
    title = "Key finance indicators",
    subtitle = paste("How much do countries invest in education? Compare expenditure per student and as a share of GDP,",
      "how this share has evolved, the place of education in government budgets, who pays for it,",
      "and how much goes to staff and to capital investment."),
    ui = ui, server = server
  )
})

# ── C2: Financing early childhood education ──────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_c2_usd", "Expenditure per child in early childhood education",
          kicker = "Expenditure per child",
          note = paste("Annual expenditure on educational institutions per full-time equivalent child, from all sources,", USD_NOTE),
          source = paste0(SRC, " — expenditure per student"), height = 1000),
        panel("ch_c2_gdpcap", "Expenditure per child relative to GDP per capita",
          kicker = "Relative to national income",
          note = "Annual expenditure on early childhood educational institutions per full-time equivalent child, as a share of GDP per capita (%)",
          source = paste0(SRC, " — expenditure per student"), height = 1000)
      ),
      panel("ch_c2_fund", "Sources of funding for early childhood education",
        kicker = "Sources of funding",
        note = FUNDING_NOTE,
        source = paste0(SRC, " — sources of funding"), height = 1000)
    )
  }

  server <- function(input, output, session, rv) {
    output$ch_c2_usd <- renderChart(barH(per_student("ISCED11_0"), list(unit = "USD", decimals = 0),
      country = rv$country, country2 = rv$country2))
    output$ch_c2_gdpcap <- renderChart(barH(per_student("ISCED11_0", unit = "PT_B1GQ_POP"),
      list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2))
    output$ch_c2_fund <- renderChart(funding_chart("ISCED11_0", rv))
  }

  PAGES[["C2"]] <<- list(
    title = "Financing early childhood education",
    subtitle = paste("How much do countries invest in early childhood education, and who pays for it?",
      "Compare expenditure per child in absolute terms and relative to national income,",
      "and the shares of funding from government, private and international sources."),
    ui = ui, server = server
  )
})

# ── C3: Financing primary and lower secondary education ──────────
local({

  ui <- function() {
    tagList(
      panel("ch_c3_grp", "Expenditure per student in primary and lower secondary education",
        kicker = "Expenditure per student",
        note = paste("Annual expenditure on educational institutions per full-time equivalent student, from all sources,", USD_NOTE),
        source = paste0(SRC, " — expenditure per student"), height = 1000),
      div(class = "panel-grid",
        panel("ch_c3_pct", "Expenditure per student relative to GDP per capita",
          kicker = "Relative to national income",
          note = "Annual expenditure on educational institutions per full-time equivalent student at the selected level, as a share of GDP per capita (%)",
          source = paste0(SRC, " — expenditure per student"), height = 1000,
          controls = pbtn_group("c3-pct-lev",
            list(c("ISCED11_1", "Primary"), c("ISCED11_2", "Lower secondary")), "ISCED11_1")),
        panel("ch_c3_fund", "Sources of funding for primary to post-secondary non-tertiary education",
          kicker = "Sources of funding",
          note = FUNDING_NOTE,
          source = paste0(SRC, " — sources of funding"), height = 1000)
      )
    )
  }

  server <- function(input, output, session, rv) {

    output$ch_c3_grp <- renderChart({
      m_pri <- per_student("ISCED11_1"); m_low <- per_student("ISCED11_2")
      all_codes <- unique(c(m_pri$code, m_low$code))
      sorted <- sort_items(data.frame(code = all_codes, value = lba_pick(m_pri, all_codes), stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      groupedH(labels, list(
        list(label = "Primary",         data = lba_pick(m_pri, sorted$code), color = PALETTE[1], years = lba_years(m_pri, sorted$code)),
        list(label = "Lower secondary", data = lba_pick(m_low, sorted$code), color = PALETTE[2], years = lba_years(m_low, sorted$code))
      ), list(unit = "USD", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    output$ch_c3_pct <- renderChart({
      lev <- input[["c3-pct-lev"]] %||% "ISCED11_1"
      barH(per_student(lev, unit = "PT_B1GQ_POP"), list(unit = "%", decimals = 1),
        country = rv$country, country2 = rv$country2)
    })

    output$ch_c3_fund <- renderChart(funding_chart("ISCED11_1T4", rv))
  }

  PAGES[["C3"]] <<- list(
    title = "Financing primary and lower secondary education",
    subtitle = paste("How much is invested in each student in primary and lower secondary education, and who pays?",
      "Compare expenditure per student in absolute terms and relative to national income,",
      "and the shares of funding from government, private and international sources."),
    ui = ui, server = server
  )
})

# ── C4: Financing upper secondary and post-secondary non-tertiary ─
local({

  ui <- function() {
    tagList(
      panel("ch_c4_grp", "Expenditure per student in general and vocational upper secondary programmes",
        kicker = "Expenditure per student",
        note = paste("Annual expenditure on educational institutions per full-time equivalent student, from all sources,", USD_NOTE),
        source = paste0(SRC, " — expenditure per student"), height = 1000),
      div(class = "panel-grid",
        panel("ch_c4_postsec", "Expenditure per student in post-secondary non-tertiary education",
          kicker = "Post-secondary non-tertiary",
          note = paste("Annual expenditure on educational institutions per full-time equivalent student, from all sources,", USD_NOTE),
          source = paste0(SRC, " — expenditure per student"), height = 1000),
        panel("ch_c4_fund", "Sources of funding for upper secondary and post-secondary non-tertiary education",
          kicker = "Sources of funding",
          note = FUNDING_NOTE,
          source = paste0(SRC, " — sources of funding"), height = 1000)
      )
    )
  }

  server <- function(input, output, session, rv) {

    output$ch_c4_grp <- renderChart({
      m_gen <- per_student("ISCED11_34"); m_voc <- per_student("ISCED11_35")
      all_codes <- unique(c(m_gen$code, m_voc$code))
      sorted <- sort_items(data.frame(code = all_codes, value = lba_pick(m_gen, all_codes), stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      groupedH(labels, list(
        list(label = "General programmes",    data = lba_pick(m_gen, sorted$code), color = PALETTE[1], years = lba_years(m_gen, sorted$code)),
        list(label = "Vocational programmes", data = lba_pick(m_voc, sorted$code), color = PALETTE[2], years = lba_years(m_voc, sorted$code))
      ), list(unit = "USD", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    output$ch_c4_postsec <- renderChart(barH(per_student("ISCED11_4"), list(unit = "USD", decimals = 0),
      country = rv$country, country2 = rv$country2))

    # ISCED11_3_4 = upper secondary and post-secondary non-tertiary (all programmes).
    output$ch_c4_fund <- renderChart(funding_chart("ISCED11_3_4", rv))
  }

  PAGES[["C4"]] <<- list(
    title = "Financing upper secondary and post-secondary non-tertiary education",
    subtitle = paste("How does expenditure per student differ between general and vocational upper secondary programmes?",
      "Compare both, see expenditure per student in post-secondary non-tertiary education,",
      "and the shares of funding from government, private and international sources."),
    ui = ui, server = server
  )
})

# ── C5: Financing tertiary education ─────────────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_c5_usd", "Expenditure per student in tertiary education",
          kicker = "Expenditure per student",
          note = paste("Annual expenditure on tertiary educational institutions per full-time equivalent student, from all sources, including research and development,", USD_NOTE),
          source = paste0(SRC, " — expenditure per student"), height = 1000),
        panel("ch_c5_gdpcap", "Expenditure per tertiary student relative to GDP per capita",
          kicker = "Relative to national income",
          note = "Annual expenditure on tertiary educational institutions per full-time equivalent student, as a share of GDP per capita (%)",
          source = paste0(SRC, " — expenditure per student"), height = 1000)
      ),
      panel("ch_c5_fund", "Sources of funding for tertiary education",
        kicker = "Sources of funding",
        note = FUNDING_NOTE,
        source = paste0(SRC, " — sources of funding"), height = 1000),
      panel("ch_c5_trend", "Trends in expenditure on tertiary education as a share of GDP",
        kicker = "Trend",
        note = tagList("Expenditure on tertiary educational institutions from all sources as a share of GDP: ",
                       countries_and_oecd(), " (%)"),
        source = paste0(SRC, " — expenditure as a share of GDP"), height = 380)
    )
  }

  server <- function(input, output, session, rv) {
    output$ch_c5_usd <- renderChart(barH(per_student("ISCED11_5T8"), list(unit = "USD", decimals = 0),
      country = rv$country, country2 = rv$country2))
    output$ch_c5_gdpcap <- renderChart(barH(per_student("ISCED11_5T8", unit = "PT_B1GQ_POP"),
      list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2))
    output$ch_c5_fund <- renderChart(funding_chart("ISCED11_5T8", rv))
    output$ch_c5_trend <- renderChart(gdp_trend("ISCED11_5T8", rv))
  }

  PAGES[["C5"]] <<- list(
    title = "Financing tertiary education",
    subtitle = paste("Tertiary education has the highest expenditure per student and relies most on private funding.",
      "Compare expenditure per student, its size relative to national income,",
      "the shares of government, private and international funding, and how spending as a share of GDP has evolved."),
    ui = ui, server = server
  )
})
