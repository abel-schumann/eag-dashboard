# Chapter A — Education outcomes and earnings.
# A1 below is the reference implementation; A2–A4 follow the same contract.

# Order category series by the selected country (falling back to the OECD average) and
# note categories without an OECD value. Used by the field and subject charts.
order_categories <- function(series, co) {
  by <- Filter(function(s) identical(s$label, area_label(co)) && any(is.finite(s$data)), series)
  if (!length(by)) by <- Filter(function(s) any(is.finite(s$data)), series)
  if (!length(by)) return(seq_along(series[[1]]$data))
  order(-by[[1]]$data, na.last = TRUE)
}
oecd_coverage_note <- function(series, what = "fields") {
  oecd <- Filter(function(s) identical(s$label, "OECD average"), series)
  if (!length(oecd)) return(NULL)
  ok <- is.finite(oecd[[1]]$data)
  if (!any(ok)) "OECD average not available for this chart."
  else if (!all(ok)) paste0("OECD average not available for some ", what, ".")
}

# Field-of-study charts (A1, A3, A4): one dot per broad field for the OECD average, the
# highlight country and the compare country. Each area keeps a single reference year
# across fields: its most complete recent year (best_area_rows).
field_dot_chart <- function(rows, co, cc, opts) {
  rows <- best_area_rows(rows[rows$EDUCATION_FIELD %in% names(BROAD_FIELDS), , drop = FALSE], "EDUCATION_FIELD")
  keys <- names(BROAD_FIELDS)
  latest <- stats::setNames(lapply(keys, function(f)
    latest_by_area(rows[rows$EDUCATION_FIELD == f, , drop = FALSE])), keys)
  series <- country_series(keys, latest, co, cc)
  if (!any(vapply(series, function(s) any(is.finite(s$data)), logical(1)))) return(.empty_chart())
  o <- order_categories(series, co)
  series <- lapply(series, function(s) { s$data <- s$data[o]; s$years <- s$years[o]; s })
  opts$label_width <- opts$label_width %||% 320
  opts$offset <- TRUE
  opts$note <- oecd_coverage_note(series)
  dotH(unname(BROAD_FIELDS[keys[o]]), series, opts, country = co, country2 = cc)
}

# Native- vs foreign-born comparisons (A1 attainment, A2 NEET): native-born adults have
# no age at migration, so their data sit under MIGRATION_AGE = _Z rather than _T.
birth_chart <- function(flow, filters, sort_by = c("nb", "fb"), opts, rv) {
  r_nb <- fetch_data(flow, c(filters, list(BIRTH_PLACE = "NB", MIGRATION_AGE = "_Z")), start = "2010")
  r_fb <- fetch_data(flow, c(filters, list(BIRTH_PLACE = "FB", MIGRATION_AGE = "_T")), start = "2010")
  m_nb <- latest_by_area(r_nb); m_fb <- latest_by_area(r_fb)
  codes <- unique(c(m_nb$code, m_fb$code))
  key <- if (match.arg(sort_by) == "nb") m_nb else m_fb
  sorted <- sort_items(data.frame(code = codes, value = lba_pick(key, codes), stringsAsFactors = FALSE))
  groupedH(vapply(sorted$code, area_label, character(1)), list(
    list(label = "Native-born",  data = lba_pick(m_nb, sorted$code), color = PALETTE[1], years = lba_years(m_nb, sorted$code)),
    list(label = "Foreign-born", data = lba_pick(m_fb, sorted$code), color = PALETTE[3], years = lba_years(m_fb, sorted$code))
  ), opts, country = rv$country, country2 = rv$country2)
}

ATTAINMENT_LEVELS <- list(c("ISCED11A_0T2", "Below upper secondary"),
  c("ISCED11A_3_4", "Upper secondary or post-secondary non-tertiary"), c("ISCED11A_5T8", "Tertiary"))

# ── A1: Educational attainment ───────────────────────────────────
local({
  FSRC <- paste0(SRC, " — attainment")

  ui <- function() {
    tagList(
      panel("ch_a1_stack", "Educational attainment of adults",
        kicker = "Attainment",
        note = "Distribution of adults by highest level of education attained (%)",
        source = FSRC, height = 1000,
        controls = tagList(
          pbtn_group("a1-age", list(c("Y25T64", "25-64 year-olds"), c("Y25T34", "25-34 year-olds")), "Y25T64"),
          pbtn_group("a1-sex", list(c("_T", "Total"), c("F", "Women"), c("M", "Men")), "_T")
        )),
      div(class = "panel-grid",
        panel("ch_a1_gender", "Tertiary attainment of young women and men", kicker = "Gender",
          note = "Share of 25-34 year-olds with a tertiary qualification, by gender (%)",
          source = FSRC, height = 1000),
        panel("ch_a1_migr", "Tertiary attainment by country of birth", kicker = "Country of birth",
          note = "Share of adults with a tertiary qualification, native-born and foreign-born (%)",
          source = paste0(SRC, " — attainment by country of birth"), height = 1000,
          controls = pbtn_group("a1-migr-age",
            list(c("Y25T64", "25-64 year-olds"), c("Y25T34", "25-34 year-olds")), "Y25T64"))
      ),
      div(class = "panel-grid",
        panel("ch_a1_trend", "Trends in tertiary attainment of young adults", kicker = "Trend",
          note = tagList("Share of 25-34 year-olds with a tertiary qualification in ", hl_name(), cmp_and(),
                         ", compared with the OECD and EU averages (%)"),
          source = FSRC, height = 480),
        panel("ch_a1_field", "Fields of study of tertiary-educated adults", kicker = "Field of study",
          note = tagList("Distribution of 25-64 year-olds with a tertiary qualification by field of study (%): ",
                         countries_and_oecd()),
          source = paste0(SRC, " — attainment by field of study"), height = 480)
      )
    )
  }

  server <- function(input, output, session, rv) {

    # Stacked distribution: below upper secondary / upper secondary / tertiary, sorted by tertiary.
    output$ch_a1_stack <- renderChart({
      age <- input[["a1-age"]] %||% "Y25T64"
      sex <- input[["a1-sex"]] %||% "_T"
      r_low  <- fetch_data("attainment", list(SEX = sex, AGE = age, ATTAINMENT_LEV = "ISCED11A_0T2"), start = "2015")
      r_mid  <- fetch_data("attainment", list(SEX = sex, AGE = age, ATTAINMENT_LEV = "ISCED11A_3_4"), start = "2015")
      r_tert <- fetch_data("attainment", list(SEX = sex, AGE = age, ATTAINMENT_LEV = "ISCED11A_5T8"), start = "2015")
      parts <- common_latest(list(r_low, r_mid, r_tert))
      m_low <- parts[[1]]; m_mid <- parts[[2]]; m_tert <- parts[[3]]
      codes <- unique(c(m_tert$code, m_mid$code, m_low$code))
      sorted <- sort_items(data.frame(code = codes,
                                      value = lba_pick(m_tert, codes), stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      stackedH(labels, list(
        list(label = "Below upper secondary", data = lba_pick(m_low, sorted$code),  color = PALETTE[4], years = lba_years(m_low, sorted$code)),
        list(label = "Upper secondary or post-secondary non-tertiary", data = lba_pick(m_mid, sorted$code), color = PALETTE[3], years = lba_years(m_mid, sorted$code)),
        list(label = "Tertiary",              data = lba_pick(m_tert, sorted$code), color = PALETTE[1], years = lba_years(m_tert, sorted$code))
      ), list(unit = "%", max = 100), country = rv$country, country2 = rv$country2)
    })

    # Women vs men, grouped, sorted by women's share.
    output$ch_a1_gender <- renderChart({
      r_f <- fetch_data("attainment", list(SEX = "F", AGE = "Y25T34", ATTAINMENT_LEV = "ISCED11A_5T8"), start = "2015")
      r_m <- fetch_data("attainment", list(SEX = "M", AGE = "Y25T34", ATTAINMENT_LEV = "ISCED11A_5T8"), start = "2015")
      m_f <- latest_by_area(r_f); m_m <- latest_by_area(r_m)
      codes <- unique(c(m_f$code, m_m$code))
      sorted <- sort_items(data.frame(code = codes, value = lba_pick(m_f, codes), stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      groupedH(labels, list(
        list(label = "Women", data = lba_pick(m_f, sorted$code), color = PALETTE[5], years = lba_years(m_f, sorted$code)),
        list(label = "Men",   data = lba_pick(m_m, sorted$code), color = PALETTE[1], years = lba_years(m_m, sorted$code))
      ), list(unit = "%", max = 100), country = rv$country, country2 = rv$country2)
    })

    output$ch_a1_migr <- renderChart({
      age <- input[["a1-migr-age"]] %||% "Y25T64"
      birth_chart("attainment_migr", list(SEX = "_T", AGE = age, ATTAINMENT_LEV = "ISCED11A_5T8"),
                  "nb", list(unit = "%", max = 100), rv)
    })

    output$ch_a1_trend <- renderChart({
      co <- rv$country; cc <- rv$country2
      rows <- fetch_data("attainment",
        list(SEX = "_T", AGE = "Y25T34",
             ATTAINMENT_LEV = "ISCED11A_5T8"), start = "2000")
      mine <- by_year(rows, co); oecd <- by_year(rows, "OECD"); eu <- by_year(rows, "EU25")
      cmp  <- if (!is.null(cc) && cc != co) by_year(rows, cc) else NULL
      years <- sort(unique(c(mine$years, oecd$years, eu$years, if (!is.null(cmp)) cmp$years)))
      pick <- function(s) s$values[match(years, s$years)]
      series <- list(list(label = area_label(co), data = pick(mine), color = HL_COLOR))
      if (!is.null(cmp) && length(cmp$years))
        series <- c(series, list(list(label = area_label(cc), data = pick(cmp), color = CMP_COLOR)))
      series <- c(series,
        list(list(label = "OECD average", data = pick(oecd), color = "#003865"),
             list(label = "EU25 average", data = pick(eu),   color = "#9DC3E6")))
      lineChart(years, series, list(unit = "%"))
    })

    output$ch_a1_field <- renderChart({
      rows <- fetch_data("attainment_field",
        list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_5T8",
             EDUCATION_FIELD = names(BROAD_FIELDS)), start = "2010")
      field_dot_chart(rows, rv$country, rv$country2, list(unit = "%", decimals = 1))
    })
  }

  PAGES[["A1"]] <<- list(
    title = "Educational attainment",
    subtitle = paste("How educated are adults? Compare the highest level of education that adults have attained,",
      "the large gains in tertiary attainment among younger generations, the gaps between women and men and",
      "between native-born and foreign-born adults, and the fields in which tertiary-educated adults studied."),
    ui = ui, server = server
  )
})

# ── A2: Transition from education to work ────────────────────────
local({
  FSRC <- paste0(SRC, " — education and work status of young adults")

  ui <- function() {
    tagList(
      panel("ch_a2_rate", "Young adults not in employment, education or training (NEET)",
        kicker = "NEET rate",
        note = "Share of young adults in the selected age group who are neither employed nor in education or training (%)",
        source = FSRC, height = 1000,
        controls = pbtn_group("a2-age",
          list(c("Y15T19", "15-19 year-olds"), c("Y18T24", "18-24 year-olds"),
               c("Y20T24", "20-24 year-olds"), c("Y15T29", "15-29 year-olds")),
          "Y18T24")),
      div(class = "panel-grid",
        panel("ch_a2_comp", "Unemployed and inactive NEETs", kicker = "Labour market status",
          note = "Share of 18-24 year-olds who are not in employment, education or training, by whether they are unemployed or inactive (%)",
          source = FSRC, height = 1000),
        panel("ch_a2_gender", "NEET rates of young women and men", kicker = "Gender",
          note = "Share of 18-24 year-olds not in employment, education or training, by gender (%)",
          source = FSRC, height = 1000)
      ),
      panel("ch_a2_migr", "NEET rates by country of birth", kicker = "Country of birth",
        note = "Share of 18-24 year-olds not in employment, education or training, native-born and foreign-born (%)",
        source = paste0(SRC, " — NEET by country of birth"), height = 1000)
    )
  }

  server <- function(input, output, session, rv) {

    output$ch_a2_rate <- renderChart({
      age <- input[["a2-age"]] %||% "Y18T24"
      rows <- fetch_data("neet", list(SEX = "_T", AGE = age, ATTAINMENT_LEV = "_T",
        EDU_STATUS = "NED", LABOUR_FORCE_STATUS = "NE"), start = "2015")
      barH(latest_by_area(rows), list(unit = "%", max = 60), country = rv$country, country2 = rv$country2)
    })

    # Unemployed vs inactive NEETs, stacked, sorted by the NEET rate they make up.
    output$ch_a2_comp <- renderChart({
      r_une <- fetch_data("neet", list(SEX = "_T", AGE = "Y18T24", ATTAINMENT_LEV = "_T",
                                       EDU_STATUS = "NED", LABOUR_FORCE_STATUS = "UNE"), start = "2015")
      r_olf <- fetch_data("neet", list(SEX = "_T", AGE = "Y18T24", ATTAINMENT_LEV = "_T",
                                       EDU_STATUS = "NED", LABOUR_FORCE_STATUS = "OLF"), start = "2015")
      parts <- common_latest(list(r_une, r_olf), total = NULL)
      m_une <- parts[[1]]; m_olf <- parts[[2]]
      codes <- unique(c(m_une$code, m_olf$code))
      v_une <- lba_pick(m_une, codes); v_une0 <- v_une; v_une0[is.na(v_une0)] <- 0
      v_olf <- lba_pick(m_olf, codes); v_olf0 <- v_olf; v_olf0[is.na(v_olf0)] <- 0
      sorted <- sort_items(data.frame(code = codes, value = v_une0 + v_olf0, stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      stackedH(labels, list(
        list(label = "Unemployed", data = lba_pick(m_une, sorted$code), color = PALETTE[2], years = lba_years(m_une, sorted$code)),
        list(label = "Inactive",   data = lba_pick(m_olf, sorted$code), color = PALETTE[4], years = lba_years(m_olf, sorted$code))
      ), list(unit = "%"), country = rv$country, country2 = rv$country2)
    })

    output$ch_a2_gender <- renderChart({
      r_f <- fetch_data("neet", list(SEX = "F", AGE = "Y18T24", ATTAINMENT_LEV = "_T",
                                     EDU_STATUS = "NED", LABOUR_FORCE_STATUS = "NE"), start = "2015")
      r_m <- fetch_data("neet", list(SEX = "M", AGE = "Y18T24", ATTAINMENT_LEV = "_T",
                                     EDU_STATUS = "NED", LABOUR_FORCE_STATUS = "NE"), start = "2015")
      m_f <- latest_by_area(r_f); m_m <- latest_by_area(r_m)
      codes <- unique(c(m_f$code, m_m$code))
      sorted <- sort_items(data.frame(code = codes, value = lba_pick(m_f, codes), stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      groupedH(labels, list(
        list(label = "Women", data = lba_pick(m_f, sorted$code), color = PALETTE[5], years = lba_years(m_f, sorted$code)),
        list(label = "Men",   data = lba_pick(m_m, sorted$code), color = PALETTE[1], years = lba_years(m_m, sorted$code))
      ), list(unit = "%", max = 60), country = rv$country, country2 = rv$country2)
    })

    output$ch_a2_migr <- renderChart({
      birth_chart("neet_migr", list(SEX = "_T", AGE = "Y18T24", EDU_STATUS = "NED", LABOUR_FORCE_STATUS = "NE"), "fb", list(unit = "%"), rv)
    })
  }

  PAGES[["A2"]] <<- list(
    title = "Transition from education to work",
    subtitle = paste("How many young adults are neither in employment nor in education or training (NEET)?",
      "Compare NEET rates across age groups, whether NEETs are looking for work or inactive,",
      "and how rates differ between young women and men and by country of birth."),
    ui = ui, server = server
  )
})

# ── A3: Labour market outcomes ───────────────────────────────────
local({

  sex_buttons <- function(id) pbtn_group(id, list(c("_T", "Total"), c("F", "Women"), c("M", "Men")), "_T")

  by_attainment <- function(flow, sex, sort_level) {
    m <- lapply(ATTAINMENT_LEVELS, function(l) latest_by_area(
      fetch_data(flow, list(SEX = sex, AGE = "Y25T64", ATTAINMENT_LEV = l[[1]]), start = "2015")))
    codes <- unique(unlist(lapply(m, function(x) x$code)))
    sorted <- sort_items(data.frame(code = codes,
      value = lba_pick(m[[sort_level]], codes), stringsAsFactors = FALSE))
    cols <- c(PALETTE[4], PALETTE[3], PALETTE[1])
    list(labels = vapply(sorted$code, area_label, character(1)),
         series = lapply(seq_along(m), function(i) list(label = ATTAINMENT_LEVELS[[i]][[2]],
           data = lba_pick(m[[i]], sorted$code), color = cols[i], years = lba_years(m[[i]], sorted$code))))
  }

  ui <- function() {
    tagList(
      panel("ch_a3_emp", "Employment rates by educational attainment", kicker = "Employment",
          note = "Share of 25-64 year-olds who are employed, by highest level of education attained (%)",
          source = paste0(SRC, " — employment rates"), height = 1300,
          controls = sex_buttons("a3-emp-sex")),
        panel("ch_a3_lm", "Unemployment, labour force participation and inactivity rates", kicker = "Labour market status",
          note = "25-64 year-olds, by highest level of education attained (%). Unemployment rates are a share of the labour force; participation and inactivity rates are a share of the population.",
          source = paste0(SRC, " — unemployment, participation and inactivity rates"), height = 1300,
          controls = tagList(
            pbtn_group("a3-measure",
              list(c("unemp_rate", "Unemployment"), c("lf_rate", "Participation"), c("inactivity", "Inactivity")),
              "unemp_rate"),
            sex_buttons("a3-lm-sex"))),
      div(class = "panel-grid",
        panel("ch_a3_duration", "Long-term unemployment",
          kicker = "Duration of unemployment",
          note = "Share of unemployed 25-64 year-olds who have been unemployed for 12 months or more (%)",
          source = paste0(SRC, " — duration of unemployment"), height = 1000,
          controls = pbtn_group("a3-dur-att",
            c(list(c("_T", "All levels")), ATTAINMENT_LEVELS), "_T")),
        panel("ch_a3_field", "Unemployment rates of tertiary-educated adults by field of study",
          kicker = "Field of study",
          note = tagList("Share of 25-64 year-olds with a tertiary qualification in the labour force who are unemployed (%): ",
                         countries_and_oecd()),
          source = paste0(SRC, " — unemployment rates by field of study"), height = 480)
      )
    )
  }

  server <- function(input, output, session, rv) {

    output$ch_a3_emp <- renderChart({
      d <- by_attainment("emp_rate", input[["a3-emp-sex"]] %||% "_T", 3)
      groupedH(d$labels, d$series, list(unit = "%", max = 100), country = rv$country, country2 = rv$country2)
    })

    # Participation is sorted by tertiary; unemployment and inactivity by below upper secondary.
    output$ch_a3_lm <- renderChart({
      measure <- input[["a3-measure"]] %||% "unemp_rate"
      d <- by_attainment(measure, input[["a3-lm-sex"]] %||% "_T",
                         if (identical(measure, "lf_rate")) 3 else 1)
      groupedH(d$labels, d$series, list(unit = "%"), country = rv$country, country2 = rv$country2)
    })

    output$ch_a3_duration <- renderChart({
      att <- input[["a3-dur-att"]] %||% "_T"
      rows <- fetch_data("unemp_duration",
        list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = att,
             MEASURE = "POP", DURATION_UNEMP = "M_GE12", UNIT_MEASURE = "PT_UNEMPT_SUB"), start = "2010")
      barH(latest_by_area(rows), list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    output$ch_a3_field <- renderChart({
      rows <- fetch_data("unemp_field",
        list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_5T8",
             EDUCATION_FIELD = names(BROAD_FIELDS)), start = "2010")
      field_dot_chart(rows, rv$country, rv$country2, list(unit = "%", decimals = 1))
    })
  }

  PAGES[["A3"]] <<- list(
    title = "Labour market outcomes",
    subtitle = paste("How does educational attainment affect people's chances in the labour market?",
      "Compare employment, unemployment, participation and inactivity rates of adults by level of education,",
      "the share of unemployed people who have been looking for work for a year or more,",
      "and how unemployment among tertiary-educated adults varies by field of study."),
    ui = ui, server = server
  )
})

# ── A4: Earnings advantages ──────────────────────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_a4_rel", "Relative earnings by educational attainment", kicker = "Relative earnings",
          note = "Earnings of 25-64 year-old workers with below upper secondary and with tertiary education, relative to those with upper secondary education (upper secondary = 100). In Colombia, France, Italy, Peru and Switzerland, the reference group also includes post-secondary non-tertiary education.",
          source = paste0(SRC, " — relative earnings"), height = 1000),
        panel("ch_a4_distr", "Workers earning more than twice the median", kicker = "Distribution of earnings",
          note = "Share of 25-64 year-old workers with earnings more than twice the median earnings, by educational attainment (%)",
          source = paste0(SRC, " — distribution of earnings"), height = 1000,
          controls = pbtn_group("a4-distr-att", ATTAINMENT_LEVELS, "ISCED11A_5T8"))
      ),
      div(class = "panel-grid",
        panel("ch_a4_gender", "Women's earnings as a share of men's", kicker = "Gender",
          note = "Earnings of 25-64 year-old women as a percentage of men's earnings, by educational attainment",
          source = paste0(SRC, " — earnings by gender"), height = 1000,
          controls = pbtn_group("a4-gender-att",
            c(list(c("_T", "All levels")), ATTAINMENT_LEVELS), "_T")),
        panel("ch_a4_field", "Relative earnings of tertiary-educated workers by field of study", kicker = "Field of study",
          note = tagList("Earnings of 25-64 year-old tertiary-educated workers in each field relative to all tertiary-educated workers (= 100): ",
                         countries_and_oecd()),
          source = paste0(SRC, " — earnings by field of study"), height = 480)
      )
    )
  }

  server <- function(input, output, session, rv) {

    output$ch_a4_rel <- renderChart({
      r_low  <- fetch_data("earn_rel", list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_0T2", WORK_TIME_ARNGMNT = "_T"), start = "2015")
      r_tert <- fetch_data("earn_rel", list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_5T8", WORK_TIME_ARNGMNT = "_T"), start = "2015")
      m_low <- latest_by_area(r_low); m_tert <- latest_by_area(r_tert)
      codes <- unique(c(m_tert$code, m_low$code))
      sorted <- sort_items(data.frame(code = codes, value = lba_pick(m_tert, codes), stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      groupedH(labels, list(
        list(label = "Below upper secondary", data = lba_pick(m_low, sorted$code),  color = PALETTE[4], years = lba_years(m_low, sorted$code)),
        list(label = "Tertiary",              data = lba_pick(m_tert, sorted$code), color = PALETTE[1], years = lba_years(m_tert, sorted$code))
      ), list(unit = "", decimals = 0, ref_line = 100), country = rv$country, country2 = rv$country2)
    })

    # One OECD-published income band, with no addition of adjacent bands.
    output$ch_a4_distr <- renderChart({
      att <- input[["a4-distr-att"]] %||% "ISCED11A_5T8"
      rows <- fetch_data("earn_distr", list(SEX = "_T", AGE = "Y25T64",
        ATTAINMENT_LEV = att, INCOME = "MIGT_200"), start = "2015")
      barH(latest_by_area(rows), list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    output$ch_a4_gender <- renderChart({
      att <- input[["a4-gender-att"]] %||% "_T"
      rows <- fetch_data("earn_gender", list(AGE = "Y25T64", ATTAINMENT_LEV = att, WORK_TIME_ARNGMNT = "_T"), start = "2015")
      barH(latest_by_area(rows), list(unit = "%", decimals = 1, ref_line = 100), country = rv$country, country2 = rv$country2)
    })

    output$ch_a4_field <- renderChart({
      rows <- fetch_data("earn_field",
        list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_5T8",
             EDUCATION_FIELD = names(BROAD_FIELDS), WORK_TIME_ARNGMNT = "_T"), start = "2010")
      field_dot_chart(rows, rv$country, rv$country2, list(unit = "", decimals = 0, scale = TRUE, ref_line = 100))
    })
  }

  PAGES[["A4"]] <<- list(
    title = "Earnings advantages",
    subtitle = paste("How much more do tertiary-educated workers earn? Workers with higher levels of education generally earn more.",
      "Compare earnings by educational attainment, the share of workers earning more than twice the median,",
      "the gap between women's and men's earnings, and how the earnings of tertiary-educated workers vary by field of study."),
    ui = ui, server = server
  )
})
