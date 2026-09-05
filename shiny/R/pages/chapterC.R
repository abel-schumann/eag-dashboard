# Chapter C — Financial Resources for Education. Port of js/pages/chapterC.js.

# ── C1: Key Finance Indicators ───────────────────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_c1_usd", "Annual expenditure per student (primary to tertiary)",
          kicker = "Spending per Student",
          note = "USD PPP per full-time-equivalent student, all educational institutions, all sources (includes tertiary research expenditure)",
          source = paste0(SRC, " — exp_per_student"), height = 1000),
        panel("ch_c1_gdp", "Expenditure on education as % of GDP",
          kicker = "Expenditure vs GDP",
          note = "% of GDP, all educational institutions",
          source = paste0(SRC, " — exp_gdp"), height = 1000,
          controls = pbtn_group("c1-gdp-src",
            list(c("_T", "All sources"), c("S13", "Public only")), "_T"))
      ),
      panel("ch_c1_trend", "Education spending as % of GDP over time",
        kicker = "Trend",
        note = "% of GDP, primary to tertiary, all sources",
        source = paste0(SRC, " — exp_gdp"), height = 340),
      panel("ch_c1_gov", "Education as a share of total government expenditure",
        kicker = "Government Budgets",
        note = "% of general government expenditure, primary to tertiary",
        source = paste0(SRC, " — gov_exp_share"), height = 1000),
      div(class = "panel-grid",
        panel("ch_c1_staff", "Staff compensation as share of current expenditure",
          kicker = "Staff Costs",
          note = "% of total current expenditure, all educational institutions",
          source = paste0(SRC, " — exp_staff / exp_cur_cap"), height = 1000),
        panel("ch_c1_curcap", "Current and capital expenditure breakdown",
          kicker = "Current vs Capital",
          note = "% of total expenditure, all educational institutions",
          source = paste0(SRC, " — exp_cur_cap"), height = 1000)
      )
    )
  }

  server <- function(input, output, session, rv) {

    # exp_per_student: pin EXP_SOURCE, EXP_DESTINATION, EXPENDITURE_TYPE, PRICE_BASE, UNIT_MEASURE
    output$ch_c1_usd <- renderChart({
      rows <- fetch_data("exp_per_student", list(
        EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU",
        EXPENDITURE_TYPE = "DIR_EXP", PRICE_BASE = "V", UNIT_MEASURE = "USD_PPP_ST"
      ), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "USD PPP", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    # exp_gdp: EXPENDITURE_TYPE, PRICE_BASE, UNIT_MEASURE all pinned; pin EXP_DESTINATION
    output$ch_c1_gdp <- renderChart({
      src <- input[["c1-gdp-src"]] %||% "_T"
      rows <- fetch_data("exp_gdp", list(
        EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = src, EXP_DESTINATION = "INST_EDU"
      ), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "%", decimals = 2, max = 10), country = rv$country, country2 = rv$country2)
    })

    output$ch_c1_trend <- renderChart({
      co <- rv$country; cc <- rv$country2
      rows <- fetch_data("exp_gdp", list(
        EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU"
      ), start = "2000")
      mine <- by_year(rows, co); oecd <- by_year(rows, "OECD")
      cmp  <- if (!is.null(cc) && cc != co) by_year(rows, cc) else NULL
      years <- sort(unique(c(mine$years, oecd$years, if (!is.null(cmp)) cmp$years)))
      pick <- function(s) s$values[match(years, s$years)]
      series <- list(list(label = area_label(co), data = pick(mine), color = HL_COLOR))
      if (!is.null(cmp) && length(cmp$years))
        series <- c(series, list(list(label = area_label(cc), data = pick(cmp), color = CMP_COLOR)))
      series <- c(series, list(list(label = "OECD average", data = pick(oecd), color = "#003865")))
      lineChart(years, series, list(unit = "%"))
    })

    # gov_exp_share: all dims except EDUCATION_LEV are pinned by the flow
    output$ch_c1_gov <- renderChart({
      rows <- fetch_data("gov_exp_share", list(EDUCATION_LEV = "ISCED11_1T8"), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "%", decimals = 2), country = rv$country, country2 = rv$country2)
    })

    # Staff compensation as % of total current expenditure (derived from USD_PPP amounts).
    # exp_staff: EXP_SOURCE pinned _T; pin EXP_DESTINATION, EXPENDITURE_TYPE, PRICE_BASE, UNIT_MEASURE
    # exp_cur_cap: EXP_SOURCE pinned _T; pin EXP_DESTINATION, EXPENDITURE_TYPE, PRICE_BASE, UNIT_MEASURE
    output$ch_c1_staff <- renderChart({
      base <- list(EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU",
                  PRICE_BASE = "V", UNIT_MEASURE = "USD_PPP")
      r_comp <- fetch_data("exp_staff",   c(base, list(EXPENDITURE_TYPE = "CUR_COMP")), start = "2015")
      r_cur  <- fetch_data("exp_cur_cap", c(base, list(EXPENDITURE_TYPE = "CUR")),      start = "2015")
      m_comp <- latest_by_area(r_comp); m_cur <- latest_by_area(r_cur)
      items <- same_year_ratio(m_comp, m_cur, m_comp$code, multiplier = 100)
      items <- items[!is.na(items$value), , drop = FALSE]
      barH(items, list(unit = "%", decimals = 1, max = 100), country = rv$country, country2 = rv$country2)
    })

    # Current vs capital as a 100%-stacked split from USD_PPP amounts.
    output$ch_c1_curcap <- renderChart({
      base <- list(EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU",
                  PRICE_BASE = "V", UNIT_MEASURE = "USD_PPP")
      r_cur <- fetch_data("exp_cur_cap", c(base, list(EXPENDITURE_TYPE = "CUR")), start = "2015")
      r_cap <- fetch_data("exp_cur_cap", c(base, list(EXPENDITURE_TYPE = "CAP")), start = "2015")
      m_cur <- latest_by_area(r_cur); m_cap <- latest_by_area(r_cap)
      split <- same_year_split(m_cur, m_cap)
      split <- split[!is.na(split$first_value) & !is.na(split$second_value), , drop = FALSE]
      if (!nrow(split)) stop("No same-year current and capital expenditure data available.")
      sorted <- sort_items(data.frame(code = split$code, value = split$first_value,
                                      year = split$year, stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      row_for <- match(sorted$code, split$code)
      stackedH(labels, list(
        list(label = "Current expenditure",
             data = split$first_value[row_for], color = PALETTE[1],
             years = split$year[row_for]),
        list(label = "Capital expenditure",
             data = split$second_value[row_for], color = PALETTE[3],
             years = split$year[row_for])
      ), list(unit = "%", max = 100), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["C1"]] <<- list(
    title = "Key Finance Indicators",
    subtitle = paste("A system-wide snapshot of education finance: how much countries spend per student,",
      "what share of GDP goes to education, how prominent education is in government budgets,",
      "and how the money is allocated between staff and capital investment."),
    ui = ui, server = server
  )
})

# ── C2: Financing Early Childhood ────────────────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_c2_usd", "Annual spending per child in early childhood education",
          kicker = "Spending per Child",
          note = "USD PPP per full-time-equivalent student, all educational institutions, all sources",
          source = paste0(SRC, " — exp_per_student"), height = 1000),
        panel("ch_c2_gdpcap", "Spending per child as % of GDP per capita",
          kicker = "Relative to Income",
          note = "Per full-time-equivalent student, % of GDP per capita, early childhood education",
          source = paste0(SRC, " — exp_per_student"), height = 1000)
      ),
      panel("ch_c2_fund", "Government and private funding of early childhood education",
        kicker = "Funding Sources",
        note = "% of expenditure after transfers — government, private, and international sources. Complete same-year distributions only; invalid shares and totals over 0.2 percentage points from 100 omitted, including non-additive averages.",
        source = paste0(SRC, " — fund_source"), height = 1000)
    )
  }

  server <- function(input, output, session, rv) {

    output$ch_c2_usd <- renderChart({
      rows <- fetch_data("exp_per_student", list(
        EDUCATION_LEV = "ISCED11_0", EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU",
        EXPENDITURE_TYPE = "DIR_EXP", PRICE_BASE = "V", UNIT_MEASURE = "USD_PPP_ST"
      ), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "USD PPP", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    output$ch_c2_gdpcap <- renderChart({
      rows <- fetch_data("exp_per_student", list(
        EDUCATION_LEV = "ISCED11_0", EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU",
        EXPENDITURE_TYPE = "DIR_EXP", PRICE_BASE = "_Z", UNIT_MEASURE = "PT_B1GQ_POP"
      ), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    # fund_source: pin EXP_DESTINATION, UNIT_MEASURE, PRICE_BASE, Q_SHEET (2 codes: _Z/SOURCE)
    output$ch_c2_fund <- renderChart({
      base <- list(EDUCATION_LEV = "ISCED11_0", EXP_DESTINATION = "INST_EDU",
                  UNIT_MEASURE = "PT_EXP", PRICE_BASE = "_Z", Q_SHEET = "_Z")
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
    })
  }

  PAGES[["C2"]] <<- list(
    title = "Financing Early Childhood",
    subtitle = paste("How much do countries invest in early childhood education, and who pays for it?",
      "Compare spending per child in absolute terms and relative to national income,",
      "alongside the split between public and private funding."),
    ui = ui, server = server
  )
})

# ── C3: Financing Primary & Lower Secondary ──────────────────────
local({

  ui <- function() {
    tagList(
      panel("ch_c3_grp", "Annual spending per student — primary vs lower secondary",
        kicker = "Spending per Student",
        note = "USD PPP per full-time-equivalent student, all educational institutions, all sources",
        source = paste0(SRC, " — exp_per_student"), height = 1000),
      div(class = "panel-grid",
        panel("ch_c3_pct", "Spending per student as % of GDP per capita",
          kicker = "Relative to Income",
          note = "Per full-time-equivalent student, % of GDP per capita, all educational institutions",
          source = paste0(SRC, " — exp_per_student"), height = 1000,
          controls = pbtn_group("c3-pct-lev",
            list(c("ISCED11_1", "Primary"), c("ISCED11_2", "Lower secondary")), "ISCED11_1")),
        panel("ch_c3_fund", "Government and private funding — primary through post-secondary non-tertiary",
          kicker = "Funding Sources",
          note = "% of expenditure after transfers — government, private, and international sources. Complete same-year distributions only; invalid shares and totals over 0.2 percentage points from 100 omitted, including non-additive averages.",
          source = paste0(SRC, " — fund_source"), height = 1000)
      )
    )
  }

  server <- function(input, output, session, rv) {

    output$ch_c3_grp <- renderChart({
      base <- list(EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU", EXPENDITURE_TYPE = "DIR_EXP",
                  PRICE_BASE = "V", UNIT_MEASURE = "USD_PPP_ST")
      r_pri <- fetch_data("exp_per_student", c(base, list(EDUCATION_LEV = "ISCED11_1")), start = "2015")
      r_low <- fetch_data("exp_per_student", c(base, list(EDUCATION_LEV = "ISCED11_2")), start = "2015")
      m_pri <- latest_by_area(r_pri); m_low <- latest_by_area(r_low)
      all_codes <- unique(c(m_pri$code, m_low$code))
      sorted <- sort_items(data.frame(code = all_codes, value = lba_pick(m_pri, all_codes), stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      groupedH(labels, list(
        list(label = "Primary",         data = lba_pick(m_pri, sorted$code), color = PALETTE[1], years = lba_years(m_pri, sorted$code)),
        list(label = "Lower secondary", data = lba_pick(m_low, sorted$code), color = PALETTE[2], years = lba_years(m_low, sorted$code))
      ), list(unit = "USD PPP", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    output$ch_c3_pct <- renderChart({
      lev <- input[["c3-pct-lev"]] %||% "ISCED11_1"
      rows <- fetch_data("exp_per_student", list(
        EDUCATION_LEV = lev, EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU",
        EXPENDITURE_TYPE = "DIR_EXP", PRICE_BASE = "_Z", UNIT_MEASURE = "PT_B1GQ_POP"
      ), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    # Use ISCED11_1T4 (primary to post-secondary non-tertiary) for broadest coverage.
    output$ch_c3_fund <- renderChart({
      base <- list(EDUCATION_LEV = "ISCED11_1T4", EXP_DESTINATION = "INST_EDU",
                  UNIT_MEASURE = "PT_EXP", PRICE_BASE = "_Z", Q_SHEET = "_Z")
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
    })
  }

  PAGES[["C3"]] <<- list(
    title = "Financing Primary & Lower Secondary",
    subtitle = paste("How does spending compare across primary and lower secondary education?",
      "Explore per-student costs in absolute terms and relative to national income,",
      "alongside the split between public and private funding."),
    ui = ui, server = server
  )
})

# ── C4: Financing Upper Secondary & Vocational ───────────────────
local({

  ui <- function() {
    tagList(
      panel("ch_c4_grp", "Annual spending per student — general vs vocational upper secondary",
        kicker = "Spending per Student",
        note = "USD PPP per full-time-equivalent student, all educational institutions, all sources",
        source = paste0(SRC, " — exp_per_student"), height = 1000),
      div(class = "panel-grid",
        panel("ch_c4_postsec", "Spending per student in post-secondary non-tertiary education",
          kicker = "Post-Secondary Non-Tertiary",
          note = "USD PPP per full-time-equivalent student, all educational institutions, all sources",
          source = paste0(SRC, " — exp_per_student"), height = 1000),
        panel("ch_c4_fund", "Government and private funding — upper secondary and post-secondary non-tertiary",
          kicker = "Funding Sources",
          note = "% of expenditure after transfers — government, private, and international sources. Complete same-year distributions only; invalid shares and totals over 0.2 percentage points from 100 omitted, including non-additive averages.",
          source = paste0(SRC, " — fund_source"), height = 1000)
      )
    )
  }

  server <- function(input, output, session, rv) {

    output$ch_c4_grp <- renderChart({
      base <- list(EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU", EXPENDITURE_TYPE = "DIR_EXP",
                  PRICE_BASE = "V", UNIT_MEASURE = "USD_PPP_ST")
      r_gen <- fetch_data("exp_per_student", c(base, list(EDUCATION_LEV = "ISCED11_34")), start = "2015")
      r_voc <- fetch_data("exp_per_student", c(base, list(EDUCATION_LEV = "ISCED11_35")), start = "2015")
      m_gen <- latest_by_area(r_gen); m_voc <- latest_by_area(r_voc)
      all_codes <- unique(c(m_gen$code, m_voc$code))
      sorted <- sort_items(data.frame(code = all_codes, value = lba_pick(m_gen, all_codes), stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      groupedH(labels, list(
        list(label = "General upper secondary",    data = lba_pick(m_gen, sorted$code), color = PALETTE[1], years = lba_years(m_gen, sorted$code)),
        list(label = "Vocational upper secondary", data = lba_pick(m_voc, sorted$code), color = PALETTE[2], years = lba_years(m_voc, sorted$code))
      ), list(unit = "USD PPP", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    output$ch_c4_postsec <- renderChart({
      rows <- fetch_data("exp_per_student", list(
        EDUCATION_LEV = "ISCED11_4", EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU",
        EXPENDITURE_TYPE = "DIR_EXP", PRICE_BASE = "V", UNIT_MEASURE = "USD_PPP_ST"
      ), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "USD PPP", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    # ISCED11_3_4 = upper secondary and post-secondary non-tertiary (all programmes).
    output$ch_c4_fund <- renderChart({
      base <- list(EDUCATION_LEV = "ISCED11_3_4", EXP_DESTINATION = "INST_EDU",
                  UNIT_MEASURE = "PT_EXP", PRICE_BASE = "_Z", Q_SHEET = "_Z")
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
    })
  }

  PAGES[["C4"]] <<- list(
    title = "Financing Upper Secondary & Vocational",
    subtitle = paste("How does spending differ between general and vocational upper secondary programmes?",
      "Compare per-student costs for both tracks, spending on post-secondary non-tertiary education,",
      "and the breakdown of public and private funding."),
    ui = ui, server = server
  )
})

# ── C5: Financing Tertiary Education ─────────────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_c5_usd", "Annual expenditure per student in tertiary education",
          kicker = "Spending per Student",
          note = "USD PPP per full-time-equivalent student, all educational institutions (includes research expenditure)",
          source = paste0(SRC, " — exp_per_student"), height = 1000),
        panel("ch_c5_gdpcap", "Tertiary spending per student as % of GDP per capita",
          kicker = "Relative to Income",
          note = "Per full-time-equivalent student, % of GDP per capita, all educational institutions",
          source = paste0(SRC, " — exp_per_student"), height = 1000)
      ),
      panel("ch_c5_fund", "Government and private funding of tertiary education",
        kicker = "Funding Sources",
        note = "% of expenditure after transfers — government, private, and international sources. Complete same-year distributions only; invalid shares and totals over 0.2 percentage points from 100 omitted, including non-additive averages.",
        source = paste0(SRC, " — fund_source"), height = 1000),
      panel("ch_c5_trend", "Tertiary education spending as % of GDP over time",
        kicker = "Trend",
        note = "% of GDP, tertiary education, all sources",
        source = paste0(SRC, " — exp_gdp"), height = 340)
    )
  }

  server <- function(input, output, session, rv) {

    output$ch_c5_usd <- renderChart({
      rows <- fetch_data("exp_per_student", list(
        EDUCATION_LEV = "ISCED11_5T8", EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU",
        EXPENDITURE_TYPE = "DIR_EXP", PRICE_BASE = "V", UNIT_MEASURE = "USD_PPP_ST"
      ), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "USD PPP", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    output$ch_c5_gdpcap <- renderChart({
      rows <- fetch_data("exp_per_student", list(
        EDUCATION_LEV = "ISCED11_5T8", EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU",
        EXPENDITURE_TYPE = "DIR_EXP", PRICE_BASE = "_Z", UNIT_MEASURE = "PT_B1GQ_POP"
      ), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    output$ch_c5_fund <- renderChart({
      base <- list(EDUCATION_LEV = "ISCED11_5T8", EXP_DESTINATION = "INST_EDU",
                  UNIT_MEASURE = "PT_EXP", PRICE_BASE = "_Z", Q_SHEET = "_Z")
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
    })

    output$ch_c5_trend <- renderChart({
      co <- rv$country; cc <- rv$country2
      rows <- fetch_data("exp_gdp", list(
        EDUCATION_LEV = "ISCED11_5T8", EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU"
      ), start = "2000")
      mine <- by_year(rows, co); oecd <- by_year(rows, "OECD")
      cmp  <- if (!is.null(cc) && cc != co) by_year(rows, cc) else NULL
      years <- sort(unique(c(mine$years, oecd$years, if (!is.null(cmp)) cmp$years)))
      pick <- function(s) s$values[match(years, s$years)]
      series <- list(list(label = area_label(co), data = pick(mine), color = HL_COLOR))
      if (!is.null(cmp) && length(cmp$years))
        series <- c(series, list(list(label = area_label(cc), data = pick(cmp), color = CMP_COLOR)))
      series <- c(series, list(list(label = "OECD average", data = pick(oecd), color = "#003865")))
      lineChart(years, series, list(unit = "%"))
    })
  }

  PAGES[["C5"]] <<- list(
    title = "Financing Tertiary Education",
    subtitle = paste("Tertiary education carries the highest per-student cost and the greatest reliance on private funding.",
      "Compare spending per student, its weight relative to national income,",
      "the public and private funding mix, and long-run spending trends across countries."),
    ui = ui, server = server
  )
})
