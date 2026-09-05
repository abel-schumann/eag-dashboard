# Chapter A — Education Outcomes & Earnings. Port of js/pages/chapterA.js.
# A1 below is the reference implementation; A2–A6 follow the same contract.

# ── A1: Educational Attainment ───────────────────────────────────
# Derived chart values are valid only when all source observations share a year.
same_year_ratio <- function(numerator, denominator, codes = NULL, multiplier = 1) {
  if (is.null(codes)) codes <- intersect(numerator$code, denominator$code)
  n <- lba_pick(numerator, codes); d <- lba_pick(denominator, codes)
  ny <- lba_years(numerator, codes); dy <- lba_years(denominator, codes)
  valid <- !is.na(n) & is.finite(n) & !is.na(d) & is.finite(d) & d > 0 &
    nzchar(ny) & nzchar(dy) & ny == dy
  value <- rep(NA_real_, length(codes)); value[valid] <- n[valid] / d[valid] * multiplier
  year <- ifelse(valid, ny, NA_character_)
  data.frame(code = codes, value = value, year = year, stringsAsFactors = FALSE)
}

same_year_add <- function(first, second, codes = NULL) {
  if (is.null(codes)) codes <- intersect(first$code, second$code)
  a <- lba_pick(first, codes); b <- lba_pick(second, codes)
  ay <- lba_years(first, codes); by <- lba_years(second, codes)
  valid <- !is.na(a) & is.finite(a) & !is.na(b) & is.finite(b) &
    nzchar(ay) & nzchar(by) & ay == by
  value <- rep(NA_real_, length(codes)); value[valid] <- a[valid] + b[valid]
  year <- ifelse(valid, ay, NA_character_)
  data.frame(code = codes, value = value, year = year, stringsAsFactors = FALSE)
}

same_year_split <- function(first, second, codes = NULL, total = 100) {
  if (is.null(codes)) codes <- union(first$code, second$code)
  a <- lba_pick(first, codes); b <- lba_pick(second, codes)
  ay <- lba_years(first, codes); by <- lba_years(second, codes)
  denom <- a + b
  valid <- !is.na(a) & is.finite(a) & a >= 0 & !is.na(b) & is.finite(b) & b >= 0 &
    denom > 0 & nzchar(ay) & nzchar(by) & ay == by
  first_value <- rep(NA_real_, length(codes)); second_value <- rep(NA_real_, length(codes))
  first_value[valid] <- a[valid] / denom[valid] * total
  second_value[valid] <- b[valid] / denom[valid] * total
  year <- ifelse(valid, ay, NA_character_)
  data.frame(code = codes, first_value = first_value, second_value = second_value,
             year = year, stringsAsFactors = FALSE)
}

local({
  FSRC <- paste0(SRC, " — attainment")

  ui <- function() {
    tagList(
      panel("ch_a1_stack", "Educational attainment distribution by country",
        kicker = "Attainment",
        note = "% of population — below upper secondary / upper secondary or post-secondary non-tertiary / tertiary. Complete same-year distributions only; inconsistent totals (over 0.2 percentage points from 100) omitted.",
        source = FSRC, height = 1000,
        controls = tagList(
          pbtn_group("a1-age", list(c("Y25T64", "25–64 years"), c("Y25T34", "25–34 years")), "Y25T64"),
          pbtn_group("a1-sex", list(c("_T", "Total"), c("F", "Women"), c("M", "Men")), "_T")
        )),
      div(class = "panel-grid",
        panel("ch_a1_gender", "Tertiary attainment by gender (25–34)", kicker = "Gender gap",
          note = "% of 25–34 year-olds with tertiary qualification, women vs men",
          source = FSRC, height = 1000),
        panel("ch_a1_trend", "Tertiary attainment over time (25–34)", kicker = "Trend",
          note = "%, highlight country vs OECD and EU25 averages, from 2000",
          source = FSRC, height = 340)
      )
    )
  }

  server <- function(input, output, session, rv) {

    # Stacked distribution: below upper-sec / upper-sec / tertiary, sorted by tertiary.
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
        list(label = "Upper secondary or post-secondary non-tertiary",       data = lba_pick(m_mid, sorted$code),  color = PALETTE[3], years = lba_years(m_mid, sorted$code)),
        list(label = "Tertiary",              data = lba_pick(m_tert, sorted$code), color = PALETTE[1], years = lba_years(m_tert, sorted$code))
      ), list(unit = "%", max = 100), country = rv$country, country2 = rv$country2)
    })

    # Gender gap: women vs men tertiary, grouped, sorted by women's share.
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

    # Trend line.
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
  }

  PAGES[["A1"]] <<- list(
    title = "Educational Attainment",
    subtitle = paste("How educated are adults across OECD countries?",
      "Explore the share of people with below upper secondary, upper secondary or post-secondary non-tertiary,",
      "and tertiary qualifications — and how fast the tertiary share is growing."),
    ui = ui, server = server
  )
})

# ── A2: Transition to Work (NEET) ────────────────────────────────
local({
  FSRC <- paste0(SRC, " — neet")

  ui <- function() {
    tagList(
      panel("ch_a2_rate", "NEET rate by country",
        kicker = "NEET rate",
        note = "% of young adults not in employment, education or training — all attainment levels",
        source = FSRC, height = 1000,
        controls = pbtn_group("a2-age",
          list(c("Y18T24", "18–24"), c("Y15T19", "15–19"), c("Y20T24", "20–24"), c("Y15T29", "15–29")),
          "Y18T24")),
      div(class = "panel-grid",
        panel("ch_a2_comp", "NEET composition: unemployed vs inactive (18–24)", kicker = "Composition",
          note = "% of 18–24 year-olds — unemployed NEETs vs inactive NEETs; complete same-year components only",
          source = FSRC, height = 1000),
        panel("ch_a2_gender", "NEET rate by gender (18–24)", kicker = "Gender",
          note = "% of 18–24 year-olds not in employment, education or training",
          source = FSRC, height = 1000)
      )
    )
  }

  server <- function(input, output, session, rv) {

    # NEET rate by country, age toggle.
    output$ch_a2_rate <- renderChart({
      age <- input[["a2-age"]] %||% "Y18T24"
      rows <- fetch_data("neet",
        list(SEX = "_T", AGE = age, ATTAINMENT_LEV = "_T",
             EDU_STATUS = "NED", LABOUR_FORCE_STATUS = "NE"), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year,
                          stringsAsFactors = FALSE)
      barH(items, list(unit = "%", max = 60), country = rv$country, country2 = rv$country2)
    })

    # Composition: unemployed vs inactive NEETs, stacked, sorted by total NEET desc.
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
        list(label = "Unemployed NEETs", data = lba_pick(m_une, sorted$code), color = PALETTE[2], years = lba_years(m_une, sorted$code)),
        list(label = "Inactive NEETs",   data = lba_pick(m_olf, sorted$code), color = PALETTE[4], years = lba_years(m_olf, sorted$code))
      ), list(unit = "%"), country = rv$country, country2 = rv$country2)
    })

    # NEET rate by gender, grouped, sorted by young women's share.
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
        list(label = "Young women", data = lba_pick(m_f, sorted$code), color = PALETTE[5], years = lba_years(m_f, sorted$code)),
        list(label = "Young men",   data = lba_pick(m_m, sorted$code), color = PALETTE[1], years = lba_years(m_m, sorted$code))
      ), list(unit = "%", max = 60), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["A2"]] <<- list(
    title = "Transition to Work (NEET)",
    subtitle = paste("How many young adults are neither in education nor employment?",
      "See NEET rates by country, their composition (unemployed vs inactive),",
      "and how rates differ between young women and men."),
    ui = ui, server = server
  )
})

# ── A3: Labour Market Outcomes ───────────────────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_a3_emp", "Employment rate by attainment level", kicker = "Employment",
          note = "% of adults (25–64) employed, by educational qualification",
          source = paste0(SRC, " — emp_rate"), height = 1000,
          controls = pbtn_group("a3-sex", list(c("_T", "Total"), c("F", "Women"), c("M", "Men")), "_T")),
        panel("ch_a3_lm", "Labour market rates by attainment level", kicker = "Labour market",
          note = "By educational qualification, sex filter applies — participation and inactivity are % of the population 25–64; unemployment is % of the labour force 25–64",
          source = paste0(SRC, " — unemp_rate / lf_rate / inactivity"), height = 1000,
          controls = pbtn_group("a3-measure",
            list(c("unemp_rate", "Unemployment"), c("lf_rate", "Participation"), c("inactivity", "Inactivity")),
            "unemp_rate"))
      ),
      panel("ch_a3_duration", "Long-term unemployment: share unemployed for 12 months or more",
        kicker = "Long-term unemployment",
        note = "% of unemployed adults (25–64) unemployed for 12+ months — triennial data",
        source = paste0(SRC, " — unemp_duration"), height = 1000,
        controls = pbtn_group("a3-dur-att",
          list(c("_T", "All levels"), c("ISCED11A_0T2", "Below upper secondary"),
               c("ISCED11A_3_4", "Upper secondary or post-secondary non-tertiary"), c("ISCED11A_5T8", "Tertiary")),
          "_T"))
    )
  }

  server <- function(input, output, session, rv) {

    # Employment rate by attainment level, sex toggle.
    output$ch_a3_emp <- renderChart({
      sex <- input[["a3-sex"]] %||% "_T"
      r_low  <- fetch_data("emp_rate", list(SEX = sex, AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_0T2"), start = "2015")
      r_mid  <- fetch_data("emp_rate", list(SEX = sex, AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_3_4"), start = "2015")
      r_tert <- fetch_data("emp_rate", list(SEX = sex, AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_5T8"), start = "2015")
      m_low <- latest_by_area(r_low); m_mid <- latest_by_area(r_mid); m_tert <- latest_by_area(r_tert)
      codes <- unique(c(m_tert$code, m_mid$code, m_low$code))
      sorted <- sort_items(data.frame(code = codes, value = lba_pick(m_tert, codes), stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      groupedH(labels, list(
        list(label = "Below upper secondary", data = lba_pick(m_low, sorted$code),  color = PALETTE[4], years = lba_years(m_low, sorted$code)),
        list(label = "Upper secondary or post-secondary non-tertiary",       data = lba_pick(m_mid, sorted$code),  color = PALETTE[3], years = lba_years(m_mid, sorted$code)),
        list(label = "Tertiary",              data = lba_pick(m_tert, sorted$code), color = PALETTE[1], years = lba_years(m_tert, sorted$code))
      ), list(unit = "%", max = 100), country = rv$country, country2 = rv$country2)
    })

    # Labour-market measure switcher (unemployment / participation / inactivity), sex toggle applies.
    output$ch_a3_lm <- renderChart({
      sex     <- input[["a3-sex"]] %||% "_T"
      measure <- input[["a3-measure"]] %||% "unemp_rate"
      r_low  <- fetch_data(measure, list(SEX = sex, AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_0T2"), start = "2015")
      r_mid  <- fetch_data(measure, list(SEX = sex, AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_3_4"), start = "2015")
      r_tert <- fetch_data(measure, list(SEX = sex, AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_5T8"), start = "2015")
      m_low <- latest_by_area(r_low); m_mid <- latest_by_area(r_mid); m_tert <- latest_by_area(r_tert)
      codes <- unique(c(m_low$code, m_mid$code, m_tert$code))
      # For participation, sort by tertiary desc; otherwise sort by below-upper-secondary desc.
      sort_val <- if (identical(measure, "lf_rate")) lba_pick(m_tert, codes) else lba_pick(m_low, codes)
      sorted <- sort_items(data.frame(code = codes, value = sort_val, stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      groupedH(labels, list(
        list(label = "Below upper secondary", data = lba_pick(m_low, sorted$code),  color = PALETTE[4], years = lba_years(m_low, sorted$code)),
        list(label = "Upper secondary or post-secondary non-tertiary",       data = lba_pick(m_mid, sorted$code),  color = PALETTE[3], years = lba_years(m_mid, sorted$code)),
        list(label = "Tertiary",              data = lba_pick(m_tert, sorted$code), color = PALETTE[1], years = lba_years(m_tert, sorted$code))
      ), list(unit = "%"), country = rv$country, country2 = rv$country2)
    })

    # Long-term unemployment share, attainment toggle.
    output$ch_a3_duration <- renderChart({
      att <- input[["a3-dur-att"]] %||% "_T"
      rows <- fetch_data("unemp_duration",
        list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = att,
             MEASURE = "POP", DURATION_UNEMP = "M_GE12", UNIT_MEASURE = "PT_UNEMPT_SUB"), start = "2010")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year,
                          stringsAsFactors = FALSE)
      barH(items, list(unit = "% of unemployed", decimals = 1), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["A3"]] <<- list(
    title = "Labour Market Outcomes",
    subtitle = paste("Does education pay off in the labour market?",
      "Compare employment, unemployment, participation and inactivity rates for adults",
      "at each level of qualification, and filter by gender."),
    ui = ui, server = server
  )
})

# ── A4: Earnings Advantage ───────────────────────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_a4_rel", "Earnings relative to upper secondary workers", kicker = "Relative earnings",
          note = "Index: upper secondary = 100, all workers 25–64, total hours arrangement. Baseline also includes post-secondary non-tertiary in Colombia, France, Italy, Peru and Switzerland.",
          source = paste0(SRC, " — earn_rel"), height = 1000),
        panel("ch_a4_distr", "Share of workers above 150% of median earnings", kicker = "Earnings distribution",
          note = "% of employed adults 25–64 earning more than 150% of the national median",
          source = paste0(SRC, " — earn_distr"), height = 1000,
          controls = pbtn_group("a4-distr-att",
            list(c("ISCED11A_0T2", "Below upper secondary"), c("ISCED11A_3_4", "Upper secondary or post-secondary non-tertiary"),
                 c("ISCED11A_5T8", "Tertiary")),
            "ISCED11A_5T8"))
      )
    )
  }

  server <- function(input, output, session, rv) {

    # Relative earnings: below-upper-secondary vs tertiary vs upper-secondary(=100).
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
      ), list(unit = "(index, upper sec.=100)", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    # Earnings distribution: share above 150% of median, attainment toggle, combined income bands.
    output$ch_a4_distr <- renderChart({
      att <- input[["a4-distr-att"]] %||% "ISCED11A_5T8"
      r_b1 <- fetch_data("earn_distr", list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = att, INCOME = "MIGT_150_LE200"), start = "2015")
      r_b2 <- fetch_data("earn_distr", list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = att, INCOME = "MIGT_200"), start = "2015")
      parts <- common_latest(list(r_b1, r_b2), total = NULL)
      m1 <- parts[[1]]; m2 <- parts[[2]]
      codes <- unique(c(m1$code, m2$code))
      items <- same_year_add(m1, m2, codes)
      items <- items[!is.na(items$value) & items$value >= 0, , drop = FALSE]
      barH(items, list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["A4"]] <<- list(
    title = "Earnings Advantage",
    subtitle = paste("How much more do educated workers earn?",
      "See relative earnings by qualification level (upper secondary = 100),",
      "and how earners distribute across income bands by attainment level."),
    ui = ui, server = server
  )
})

# ── A5: Outcomes by Field of Study ───────────────────────────────
local({

  # Broad ISCED-F 2013 field codes shown in every A5 panel.
  BROAD_FIELDS <- c("F01", "F02", "F03", "F04", "F05", "F06", "F07", "F08", "F09", "F10")

  # Trim verbose suffixes from field labels for display.
  trim_field_label <- function(label) {
    label <- label %||% ""
    label <- gsub("\\s*\\(broad field level\\)", "", label, ignore.case = TRUE)
    label <- gsub("\\s*\\(narrow field level\\)", "", label, ignore.case = TRUE)
    trimws(label)
  }

  # Build a field -> {label, values, and reference years} map of latest values per field.
  # Optional cmp_code collects a third series (compare country).
  build_field_map <- function(rows, country_code, cmp_code = NULL) {
    empty <- list()
    if (!nrow(rows)) return(empty)
    rows$.val <- val_col(rows)
    rows <- rows[!is.na(rows$.val) & rows$EDUCATION_FIELD %in% BROAD_FIELDS, , drop = FALSE]
    rows <- latest_area_rows(rows)
    if (!nrow(rows)) return(empty)
    has_label <- "EDUCATION_FIELD_LABEL" %in% names(rows)
    out <- list()
    for (field in unique(rows$EDUCATION_FIELD)) {
      sub <- rows[rows$EDUCATION_FIELD == field, , drop = FALSE]
      label <- if (has_label && nzchar(sub$EDUCATION_FIELD_LABEL[1] %||% "")) sub$EDUCATION_FIELD_LABEL[1] else field
      pick_row <- function(area) {
        s <- sub[sub$REF_AREA == area, , drop = FALSE]
        if (!nrow(s)) return(NULL)
        s <- s[order(s$TIME_PERIOD), , drop = FALSE]
        list(value = s$.val[nrow(s)], year = as.character(s$TIME_PERIOD[nrow(s)]))
      }
      pick_value <- function(area) { x <- pick_row(area); if (is.null(x)) NA_real_ else x$value }
      pick_year <- function(area) { x <- pick_row(area); if (is.null(x)) NA_character_ else x$year }
      out[[field]] <- list(
        label = label,
        country = pick_value(country_code), country_year = pick_year(country_code),
        oecd = pick_value("OECD"), oecd_year = pick_year("OECD"),
        cmp = if (!is.null(cmp_code)) pick_value(cmp_code) else NA_real_,
        cmp_year = if (!is.null(cmp_code)) pick_year(cmp_code) else NA_character_
      )
    }
    out
  }

  # Turn a build_field_map() result into a data.frame sorted desc by country value.
  field_items <- function(by_field) {
    if (!length(by_field)) return(data.frame(code = character(0), label = character(0),
      value = numeric(0), year = character(0), oecd = numeric(0), oecd_year = character(0),
      cmp = numeric(0), cmp_year = character(0), stringsAsFactors = FALSE))
    df <- data.frame(
      code  = names(by_field),
      label = vapply(by_field, function(e) trim_field_label(e$label), character(1)),
      value = vapply(by_field, function(e) e$country, numeric(1)),
      year  = vapply(by_field, function(e) e$country_year, character(1)),
      oecd  = vapply(by_field, function(e) e$oecd, numeric(1)),
      oecd_year = vapply(by_field, function(e) e$oecd_year, character(1)),
      cmp   = vapply(by_field, function(e) e$cmp, numeric(1)),
      cmp_year = vapply(by_field, function(e) e$cmp_year, character(1)),
      stringsAsFactors = FALSE
    )
    df <- df[!is.na(df$value), , drop = FALSE]
    df[order(-df$value), , drop = FALSE]
  }

  ui <- function() {
    tagList(
      panel("ch_a5_emp", "Employment rate of tertiary graduates by field of study",
        kicker = "Employment by field",
        note = "% employed (25–64, all tertiary), highlight country and OECD average — triennial data",
        source = paste0(SRC, " — emp_rate_field"), height = 500),
      div(class = "panel-grid",
        panel("ch_a5_unemp", "Unemployment rate of tertiary graduates by field of study",
          kicker = "Unemployment by field",
          note = "% of the labour force unemployed (25–64, all tertiary), highlight country and OECD average — triennial data",
          source = paste0(SRC, " — unemp_field"), height = 500),
        panel("ch_a5_field_att", "What tertiary-educated adults studied",
          kicker = "Field distribution",
          note = "% of tertiary-educated adults (25–64) by broad field, highlight country and OECD — latest year per area, no older-field backfilling; generic/unknown fields omitted; triennial data",
          source = paste0(SRC, " — attainment_field"), height = 500)
      ),
      panel("ch_a5_earn", "Relative earnings by field of study (highlight country)",
        kicker = "Earnings by field",
        note = "Index vs all tertiary workers = 100, workers 25–64 — triennial data",
        source = paste0(SRC, " — earn_field"), height = 500)
    )
  }

  server <- function(input, output, session, rv) {

    # Employment rate by field: highlight country vs compare vs OECD.
    # (Queries fetch all areas — country-independent so the snapshot covers every country.)
    output$ch_a5_emp <- renderChart({
      co <- rv$country; cc <- rv$country2
      cmp_code <- if (!is.null(cc) && cc != co) cc else NULL
      rows <- fetch_data("emp_rate_field",
        list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_5T8",
             EDUCATION_FIELD = BROAD_FIELDS), start = "2010")
      items <- field_items(build_field_map(rows, co, cmp_code))
      if (!nrow(items)) stop(paste("No field-level data for", area_label(co)))
      has_cmp <- !is.null(cmp_code) && any(!is.na(items$cmp))
      series <- list(list(label = area_label(co), data = items$value, color = HL_COLOR,
                          years = items$year))
      if (has_cmp) series <- c(series, list(list(label = area_label(cc), data = items$cmp,
                                                   color = CMP_COLOR, years = items$cmp_year)))
      series <- c(series, list(list(label = "OECD average", data = items$oecd,
                                     color = "#003865", years = items$oecd_year)))
      groupedH(items$label, series, list(unit = "%", max = 100, decimals = 1), country = co, country2 = cc)
    })

    # Unemployment rate by field: highlight country vs compare vs OECD (triennial).
    output$ch_a5_unemp <- renderChart({
      co <- rv$country; cc <- rv$country2
      cmp_code <- if (!is.null(cc) && cc != co) cc else NULL
      rows <- fetch_data("unemp_field",
        list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_5T8",
             EDUCATION_FIELD = BROAD_FIELDS), start = "2010")
      items <- field_items(build_field_map(rows, co, cmp_code))
      if (!nrow(items)) stop(paste("No unemployment-by-field data for", area_label(co)))
      has_cmp <- !is.null(cmp_code) && any(!is.na(items$cmp))
      series <- list(list(label = area_label(co), data = items$value, color = HL_COLOR,
                          years = items$year))
      if (has_cmp) series <- c(series, list(list(label = area_label(cc), data = items$cmp,
                                                   color = CMP_COLOR, years = items$cmp_year)))
      series <- c(series, list(list(label = "OECD average", data = items$oecd,
                                     color = "#003865", years = items$oecd_year)))
      groupedH(items$label, series, list(unit = "%", decimals = 1), country = co, country2 = cc)
    })

    # Field distribution: what tertiary-educated adults studied (triennial).
    output$ch_a5_field_att <- renderChart({
      co <- rv$country; cc <- rv$country2
      cmp_code <- if (!is.null(cc) && cc != co) cc else NULL
      rows <- fetch_data("attainment_field",
        list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_5T8",
             EDUCATION_FIELD = BROAD_FIELDS), start = "2010")
      items <- field_items(build_field_map(rows, co, cmp_code))
      if (!nrow(items)) stop(paste("No field distribution data for", area_label(co)))
      has_cmp <- !is.null(cmp_code) && any(!is.na(items$cmp))
      series <- list(list(label = area_label(co), data = items$value, color = HL_COLOR,
                          years = items$year))
      if (has_cmp) series <- c(series, list(list(label = area_label(cc), data = items$cmp,
                                                   color = CMP_COLOR, years = items$cmp_year)))
      series <- c(series, list(list(label = "OECD average", data = items$oecd,
                                     color = "#003865", years = items$oecd_year)))
      groupedH(items$label, series, list(unit = "%", decimals = 1), country = co, country2 = cc)
    })

    # Relative earnings by field, for the highlight country (falls back to OECD if unavailable).
    output$ch_a5_earn <- renderChart({
      co <- rv$country
      target_area <- co
      rows <- fetch_data("earn_field",
        list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_5T8",
             EDUCATION_FIELD = BROAD_FIELDS, WORK_TIME_ARNGMNT = "_T"), start = "2010")
      rows$.val <- val_col(rows)
      rows <- rows[rows$REF_AREA == target_area &
                   !is.na(rows$.val) & rows$EDUCATION_FIELD %in% BROAD_FIELDS, , drop = FALSE]
      if (!nrow(rows)) stop(paste("No earnings-by-field data for", area_label(target_area)))
      ord <- order(rows$EDUCATION_FIELD, rows$TIME_PERIOD)
      rows <- rows[ord, , drop = FALSE]
      keep <- !duplicated(rows$EDUCATION_FIELD, fromLast = TRUE)
      latest <- rows[keep, , drop = FALSE]
      has_label <- "EDUCATION_FIELD_LABEL" %in% names(latest)
      items <- data.frame(
        code  = latest$EDUCATION_FIELD,
        label = vapply(seq_len(nrow(latest)), function(i)
          trim_field_label(if (has_label) latest$EDUCATION_FIELD_LABEL[i] else latest$EDUCATION_FIELD[i]), character(1)),
        value = latest$.val, year = latest$TIME_PERIOD,
        stringsAsFactors = FALSE
      )
      barH(items, list(unit = "(index, all tertiary=100)", decimals = 0), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["A5"]] <<- list(
    title = "Outcomes by Field of Study",
    subtitle = paste("Which fields of study lead to the best job prospects and earnings?",
      "Compare employment rates, unemployment rates, and relative earnings across disciplines",
      "for tertiary graduates in the highlight country and OECD average."),
    ui = ui, server = server
  )
})

# ── A6: Equity in Outcomes ───────────────────────────────────────
local({

  ui <- function() {
    tagList(
      panel("ch_a6_migr", "Tertiary attainment: native- vs foreign-born", kicker = "Migration gap",
        note = "% with tertiary education, by country of birth — triennial data",
        source = paste0(SRC, " — attainment_migr"), height = 1000,
        controls = pbtn_group("a6-migr-age",
          list(c("Y25T64", "25–64 years"), c("Y25T34", "25–34 years")), "Y25T64")),
      div(class = "panel-grid",
        panel("ch_a6_neet_migr", "NEET rate: native- vs foreign-born (18–24)", kicker = "NEET by birth",
          note = "% of 18–24 year-olds not in employment or education, by country of birth — triennial data",
          source = paste0(SRC, " — neet_migr"), height = 1000),
        panel("ch_a6_earn_native", "Foreign-born earnings relative to native-born", kicker = "Earnings gap by birth",
          note = "% of native-born earnings, all qualifications combined, adults 25–64 — triennial data",
          source = paste0(SRC, " — earn_native"), height = 1000)
      ),
      div(class = "panel-grid",
        panel("ch_a6_egap", "Women's earnings as % of men's, by attainment level", kicker = "Gender pay gap",
          note = "Women's earnings as % of men's (all working hours), adults 25–64",
          source = paste0(SRC, " — earn_gender"), height = 1000,
          controls = pbtn_group("a6-egap-filter",
            list(c("_T", "All levels"), c("ISCED11A_0T2", "Below upper secondary"),
                 c("ISCED11A_3_4", "Upper secondary or post-secondary non-tertiary"), c("ISCED11A_5T8", "Tertiary")),
            "_T")),
        panel("ch_a6_egap_att", "Gender pay gap across attainment levels", kicker = "Pay gap by level",
          note = "Women's earnings as % of men's, by qualification level — highlight country vs OECD",
          source = paste0(SRC, " — earn_gender"), height = 400)
      )
    )
  }

  server <- function(input, output, session, rv) {

    # Tertiary attainment: native- vs foreign-born, age toggle.
    output$ch_a6_migr <- renderChart({
      age <- input[["a6-migr-age"]] %||% "Y25T64"
      # Native-born have no migration age, so their data sits under MIGRATION_AGE=_Z, not _T.
      r_nb <- fetch_data("attainment_migr", list(SEX = "_T", AGE = age, ATTAINMENT_LEV = "ISCED11A_5T8",
                                                 BIRTH_PLACE = "NB", MIGRATION_AGE = "_Z"), start = "2010")
      r_fb <- fetch_data("attainment_migr", list(SEX = "_T", AGE = age, ATTAINMENT_LEV = "ISCED11A_5T8",
                                                 BIRTH_PLACE = "FB", MIGRATION_AGE = "_T"), start = "2010")
      m_nb <- latest_by_area(r_nb); m_fb <- latest_by_area(r_fb)
      codes <- unique(c(m_nb$code, m_fb$code))
      sorted <- sort_items(data.frame(code = codes, value = lba_pick(m_nb, codes), stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      groupedH(labels, list(
        list(label = "Native-born",  data = lba_pick(m_nb, sorted$code), color = PALETTE[1], years = lba_years(m_nb, sorted$code)),
        list(label = "Foreign-born", data = lba_pick(m_fb, sorted$code), color = PALETTE[3], years = lba_years(m_fb, sorted$code))
      ), list(unit = "%", max = 100), country = rv$country, country2 = rv$country2)
    })

    # NEET rate: native- vs foreign-born (18-24), sorted by foreign-born desc.
    output$ch_a6_neet_migr <- renderChart({
      r_nb <- fetch_data("neet_migr", list(SEX = "_T", AGE = "Y18T24",
                                           BIRTH_PLACE = "NB", MIGRATION_AGE = "_Z",
                                           EDU_STATUS = "NED", LABOUR_FORCE_STATUS = "NE"), start = "2010")
      r_fb <- fetch_data("neet_migr", list(SEX = "_T", AGE = "Y18T24",
                                           BIRTH_PLACE = "FB", MIGRATION_AGE = "_T",
                                           EDU_STATUS = "NED", LABOUR_FORCE_STATUS = "NE"), start = "2010")
      m_nb <- latest_by_area(r_nb); m_fb <- latest_by_area(r_fb)
      codes <- unique(c(m_nb$code, m_fb$code))
      sorted <- sort_items(data.frame(code = codes, value = lba_pick(m_fb, codes), stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      groupedH(labels, list(
        list(label = "Native-born",  data = lba_pick(m_nb, sorted$code), color = PALETTE[1], years = lba_years(m_nb, sorted$code)),
        list(label = "Foreign-born", data = lba_pick(m_fb, sorted$code), color = PALETTE[3], years = lba_years(m_fb, sorted$code))
      ), list(unit = "%"), country = rv$country, country2 = rv$country2)
    })

    # Foreign-born earnings relative to native-born.
    output$ch_a6_earn_native <- renderChart({
      rows <- fetch_data("earn_native",
        list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = "_T",
             BIRTH_PLACE = "FB", MIGRATION_AGE = "_T", WORK_TIME_ARNGMNT = "_T"), start = "2010")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year,
                          stringsAsFactors = FALSE)
      barH(items, list(unit = "% of native-born earnings", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    # Gender pay gap, attainment filter.
    output$ch_a6_egap <- renderChart({
      att <- input[["a6-egap-filter"]] %||% "_T"
      rows <- fetch_data("earn_gender", list(AGE = "Y25T64", ATTAINMENT_LEV = att, WORK_TIME_ARNGMNT = "_T"), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year,
                          stringsAsFactors = FALSE)
      barH(items, list(unit = "% of men's earnings", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    # Gender pay gap across attainment levels: highlight country vs compare vs OECD.
    output$ch_a6_egap_att <- renderChart({
      co <- rv$country; cc <- rv$country2
      att_levels <- list(
        list(code = "ISCED11A_0T2", label = "Below upper sec."),
        list(code = "ISCED11A_3_4", label = "Upper secondary or post-secondary non-tertiary"),
        list(code = "ISCED11A_5T8", label = "Tertiary")
      )
      cmp_code <- if (!is.null(cc) && cc != co) cc else NULL

      maps <- lapply(att_levels, function(lev) {
        rows <- fetch_data("earn_gender",
          list(AGE = "Y25T64", ATTAINMENT_LEV = lev$code, WORK_TIME_ARNGMNT = "_T"), start = "2015")
        latest_by_area(rows)
      })
      labels <- vapply(att_levels, function(l) l$label, character(1))
      country_data <- vapply(maps, function(m) lba_value(m, co), numeric(1))
      oecd_data    <- vapply(maps, function(m) lba_value(m, "OECD"), numeric(1))
      cmp_data     <- if (!is.null(cmp_code)) vapply(maps, function(m) lba_value(m, cmp_code), numeric(1)) else NULL

      if (all(is.na(country_data)) && all(is.na(oecd_data)))
        stop(paste("No gender earnings data available for", area_label(co)))

      has_cmp <- !is.null(cmp_data) && any(!is.na(cmp_data))
      series <- list(list(label = area_label(co), data = country_data, color = HL_COLOR,
                          years = vapply(maps, function(m) lba_year(m, co), character(1))))
      if (has_cmp) series <- c(series, list(list(label = area_label(cc), data = cmp_data,
                                                   color = CMP_COLOR,
                                                   years = vapply(maps, function(m) lba_year(m, cc), character(1)))))
      series <- c(series, list(list(label = "OECD average", data = oecd_data,
                                     color = "#003865",
                                     years = vapply(maps, function(m) lba_year(m, "OECD"), character(1)))))
      groupedH(labels, series, list(unit = "% of men's earnings", decimals = 1), country = co, country2 = cc)
    })
  }

  PAGES[["A6"]] <<- list(
    title = "Equity in Outcomes",
    subtitle = paste("How equal are educational outcomes and labour market outcomes across groups?",
      "Explore attainment and NEET gaps between native- and foreign-born adults,",
      "their earnings differences, and the gender pay gap by qualification level."),
    ui = ui, server = server
  )
})
