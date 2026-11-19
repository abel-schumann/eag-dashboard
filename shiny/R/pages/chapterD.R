# Chapter D — Teachers and the Teaching Environment. Port of js/pages/chapterD.js.
# D1 below follows the A1 reference implementation; D2–D6 follow the same contract.

# ── D1: Class Size & Student–Teacher Ratios ──────────────────────────────────
compulsory_subject_rows <- function(rows, area) {
  if (!nrow(rows)) return(rows)
  # FXTM, OSTU and OSCH are children of compulsory curriculum, not exclusions.
  rows <- rows[rows$REF_AREA == area & !rows$SUBJ_TYPE %in% "NCOMPUL", , drop = FALSE]
  rows <- latest_area_rows(rows)
  rows$.val <- val_col(rows)
  rows <- rows[is.finite(rows$.val) & rows$.val >= 0 & rows$.val <= 100, , drop = FALSE]
  if (anyDuplicated(rows$SUBJ_TYPE)) stop("Subject data contain duplicate categories in the selected year.")
  rows
}

local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_d1_cls", "Average class size by country", kicker = "Class Size",
          note = "Students per class, all educational institutions",
          source = paste0(SRC, " — class_size"), height = 1000,
          controls = pbtn_group("d1-cls-lev",
            list(c("ISCED11_1", "Primary"), c("ISCED11_2", "Lower secondary")),
            "ISCED11_1")),
        panel("ch_d1_str", "Students per teaching staff by country", kicker = "Student–Teacher Ratio",
          note = "Students per teacher, all educational institutions",
          source = paste0(SRC, " — stu_teacher_ratio"), height = 1000,
          controls = pbtn_group("d1-str-lev",
            list(c("ISCED11_1", "Primary"), c("ISCED11_2", "Lower secondary"), c("ISCED11_5T8", "Tertiary")),
            "ISCED11_1"))
      )
    )
  }

  server <- function(input, output, session, rv) {

    output$ch_d1_cls <- renderChart({
      lev <- input[["d1-cls-lev"]] %||% "ISCED11_1"
      rows <- fetch_data("class_size", list(EDUCATION_LEV = lev, INST_TYPE_EDU = "INST_EDU"), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "students/class", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    output$ch_d1_str <- renderChart({
      lev <- input[["d1-str-lev"]] %||% "ISCED11_1"
      rows <- fetch_data("stu_teacher_ratio", list(EDUCATION_LEV = lev, INST_TYPE_EDU = "INST_EDU"), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "students/teacher", decimals = 1), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["D1"]] <<- list(
    title = "Class Size & Student–Teacher Ratios",
    subtitle = paste("How many students share a classroom or teacher?",
      "Explore average class sizes and student-to-teacher ratios across OECD countries,",
      "from primary to tertiary education."),
    ui = ui, server = server
  )
})

# ── D2: The Teaching Workforce ────────────────────────────────────────────────
local({

  ui <- function() {
    tagList(
      panel("ch_d2_fem", "Share of female teachers by country", kicker = "Gender",
        note = "Female teachers as a share of all teachers (%); tertiary level covers academic staff",
        source = paste0(SRC, " — teacher_gender"), height = 1000,
        controls = pbtn_group("d2-fem-lev",
          list(
            c("ISCED11_1",   "Primary"),
            c("ISCED11_2",   "Lower secondary"),
            c("ISCED11_3",   "Upper secondary"),
            c("ISCED11_5T8", "Tertiary")
          ),
          "ISCED11_1")),
      panel("ch_d2_age", "Teacher age composition by country", kicker = "Age Profile",
        note = "Share of teachers in each age group (% of total). Complete same-year distributions only; totals over 0.2 percentage points from 100 omitted, including non-additive averages.",
        source = paste0(SRC, " — teacher_age"), height = 1000,
        controls = pbtn_group("d2-age-lev",
          list(
            c("ISCED11_1", "Primary"),
            c("ISCED11_2", "Lower secondary"),
            c("ISCED11_3", "Upper secondary")
          ),
          "ISCED11_1"))
    )
  }

  server <- function(input, output, session, rv) {

    # teacher_gender: SEX has 2 codes (F/M) — must pin SEX=F; AGE has 14 codes — pin AGE=_T
    output$ch_d2_fem <- renderChart({
      lev <- input[["d2-fem-lev"]] %||% "ISCED11_1"
      rows <- fetch_data("teacher_gender", list(EDUCATION_LEV = lev, SEX = "F", AGE = "_T"), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "%", max = 100, decimals = 1), country = rv$country, country2 = rv$country2)
    })

    # teacher_age: SEX has 3 codes — pin _T; AGE has 13 codes — fetch 3 non-overlapping bands
    output$ch_d2_age <- renderChart({
      lev <- input[["d2-age-lev"]] %||% "ISCED11_1"
      r_lt30 <- fetch_data("teacher_age", list(EDUCATION_LEV = lev, SEX = "_T", AGE = "Y_LT30"), start = "2015")
      r_3049 <- fetch_data("teacher_age", list(EDUCATION_LEV = lev, SEX = "_T", AGE = "Y30T49"), start = "2015")
      r_ge50 <- fetch_data("teacher_age", list(EDUCATION_LEV = lev, SEX = "_T", AGE = "Y_GE50"), start = "2015")
      parts <- common_latest(list(r_lt30, r_3049, r_ge50))
      m_lt30 <- parts[[1]]; m_3049 <- parts[[2]]; m_ge50 <- parts[[3]]

      # Build country list sorted by share of 50+ desc (most aged workforce first)
      all_codes <- unique(c(m_ge50$code, m_3049$code, m_lt30$code))
      sorted <- sort_items(data.frame(code = all_codes,
                                      value = lba_pick(m_ge50, all_codes), stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      codes  <- sorted$code

      stackedH(labels, list(
        list(label = "Under 30",    data = lba_pick(m_lt30, codes), color = PALETTE[1], years = lba_years(m_lt30, codes)),
        list(label = "30–49",       data = lba_pick(m_3049, codes), color = PALETTE[3], years = lba_years(m_3049, codes)),
        list(label = "50 and over", data = lba_pick(m_ge50, codes), color = PALETTE[4], years = lba_years(m_ge50, codes))
      ), list(unit = "%", max = 100), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["D2"]] <<- list(
    title = "The Teaching Workforce",
    subtitle = paste("Who teaches in OECD countries?",
      "See the share of female teachers and the age profile of the profession",
      "across education levels."),
    ui = ui, server = server
  )
})

# ── D3: Teachers' Salaries ─────────────────────────────────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_d3_sta", "Statutory salary by experience level", kicker = "Statutory Salaries",
          note = "USD PPP, full-time teachers, lower secondary general education, most prevalent qualification",
          source = paste0(SRC, " — sal_statutory"), height = 1000),
        panel("ch_d3_act", "Actual teacher salaries by country", kicker = "Actual Salaries",
          note = "USD PPP, full-time teachers aged 25–64, public institutions",
          source = paste0(SRC, " — sal_actual"), height = 1000,
          controls = tagList(
            pbtn_group("d3-act-lev",
              list(c("ISCED11_1", "Primary"), c("ISCED11_24", "Lower secondary (general)"), c("ISCED11_34", "Upper secondary (general)")),
              "ISCED11_24"),
            pbtn_group("d3-act-sex",
              list(c("_T", "Total"), c("F", "Women"), c("M", "Men")),
              "_T")
          ))
      ),
      div(class = "panel-grid",
        panel("ch_d3_rel", "Teachers’ actual salaries relative to workers’ earnings", kicker = "Relative Pay",
          note = "Full-time teachers: ratio vs full-time, full-year tertiary graduates, lower secondary (general), teachers aged 25–64",
          source = paste0(SRC, " — sal_act_rel"), height = 1000),
        panel("ch_d3_trend", "Teacher salary trend since 2000", kicker = "Salary Trend",
          note = "Full-time teachers: index (2015 = 100), lower secondary (general) — no OECD aggregate is published for this series",
          source = paste0(SRC, " — sal_trend_sta / sal_trend_act"), height = 340,
          controls = pbtn_group("d3-trend-type",
            list(c("sta", "Statutory"), c("act", "Actual")),
            "sta"))
      ),
      div(class = "panel-grid",
        panel("ch_d3_sta_rel", "Teachers’ statutory salaries relative to workers’ earnings", kicker = "Statutory vs Graduates",
          note = "Full-time teachers: ratio vs full-time, full-year tertiary graduates; teachers with 15 years of experience",
          source = paste0(SRC, " — sal_sta_rel"), height = 1000,
          controls = pbtn_group("d3-staRel-lev",
            list(c("ISCED11_1", "Primary"), c("ISCED11_24", "Lower secondary (general)"), c("ISCED11_34", "Upper secondary (general)")),
            "ISCED11_24")),
        panel("ch_d3_chg", "How statutory salaries change over a teaching career", kicker = "Career Trajectory",
          note = "Most prevalent qualification, lower secondary, public institutions",
          source = paste0(SRC, " — sal_sta_change"), height = 1000,
          controls = pbtn_group("d3-chg-view",
            list(c("range", "Salary range"), c("years", "Years to reach top")),
            "range"))
      )
    )
  }

  server <- function(input, output, session, rv) {

    # sal_statutory: PERS_QUAL_LEV (6 codes) — pin TYP; PERS_EXP_LEV (4 codes) — fetch 3
    # UNIT_MEASURE (2 codes) — pin USD_PPP; EDUCATION_LEV (4 codes) — pin ISCED11_24
    output$ch_d3_sta <- renderChart({
      r_exp0 <- fetch_data("sal_statutory", list(
        UNIT_MEASURE = "USD_PPP", EDUCATION_LEV = "ISCED11_24",
        PERS_QUAL_LEV = "TYP", PERS_EXP_LEV = "EXP0"), start = "2015")
      r_exp15 <- fetch_data("sal_statutory", list(
        UNIT_MEASURE = "USD_PPP", EDUCATION_LEV = "ISCED11_24",
        PERS_QUAL_LEV = "TYP", PERS_EXP_LEV = "EXP15"), start = "2015")
      r_expmax <- fetch_data("sal_statutory", list(
        UNIT_MEASURE = "USD_PPP", EDUCATION_LEV = "ISCED11_24",
        PERS_QUAL_LEV = "TYP", PERS_EXP_LEV = "EXPMAX"), start = "2015")
      m0 <- latest_by_area(r_exp0); m15 <- latest_by_area(r_exp15); mmax <- latest_by_area(r_expmax)

      all_codes <- unique(c(m0$code, m15$code, mmax$code))
      sorted <- sort_items(data.frame(code = all_codes,
                                      value = lba_pick(m15, all_codes), stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      codes  <- sorted$code

      groupedH(labels, list(
        list(label = "Starting salary", data = lba_pick(m0, codes),   color = PALETTE[1], years = lba_years(m0, codes)),
        list(label = "After 15 years",  data = lba_pick(m15, codes),  color = PALETTE[2], years = lba_years(m15, codes)),
        list(label = "Top of scale",    data = lba_pick(mmax, codes), color = PALETTE[3], years = lba_years(mmax, codes))
      ), list(unit = "USD PPP", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    # sal_actual: UNIT_MEASURE (2) — pin USD_PPP; AGE (5) — pin Y25T64; SEX (3) — toggle
    output$ch_d3_act <- renderChart({
      lev <- input[["d3-act-lev"]] %||% "ISCED11_24"
      sex <- input[["d3-act-sex"]] %||% "_T"
      rows <- fetch_data("sal_actual", list(
        UNIT_MEASURE = "USD_PPP", EDUCATION_LEV = lev, AGE = "Y25T64", SEX = sex), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "USD PPP", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    # sal_act_rel: MEASURE (2) — pin SAL_ACT_REL_TER; UNIT_MEASURE (2) — pin FCTR_EARN_FT_TER
    # AGE (5) — pin Y25T64; SEX (3) — pin _T; EDUCATION_LEV (4) — pin ISCED11_24
    output$ch_d3_rel <- renderChart({
      rows <- fetch_data("sal_act_rel", list(
        MEASURE = "SAL_ACT_REL_TER", UNIT_MEASURE = "FCTR_EARN_FT_TER",
        EDUCATION_LEV = "ISCED11_24", AGE = "Y25T64", SEX = "_T"), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "ratio", decimals = 2), country = rv$country, country2 = rv$country2)
    })

    output$ch_d3_trend <- renderChart({
      type <- input[["d3-trend-type"]] %||% "sta"
      co <- rv$country; cc <- rv$country2
      rows <- if (type == "sta") {
        # sal_trend_sta: UNIT_MEASURE (2) — pin IX; PERS_QUAL_LEV (2) — pin TYP_EXP
        # PERS_EXP_LEV (2) — pin EXP15; PRICE_BASE (2) — pin _Z
        fetch_data("sal_trend_sta", list(
          UNIT_MEASURE = "IX", EDUCATION_LEV = "ISCED11_24",
          PERS_QUAL_LEV = "TYP_EXP", PERS_EXP_LEV = "EXP15", PRICE_BASE = "_Z"), start = "2000")
      } else {
        # sal_trend_act: UNIT_MEASURE (2) — pin IX; PRICE_BASE (2) — pin _Z
        # AGE/SEX/PERS_TYPE/PERS_QUAL_LEV/PERS_EXP_LEV all single-code (auto-pinned)
        fetch_data("sal_trend_act", list(
          UNIT_MEASURE = "IX", EDUCATION_LEV = "ISCED11_24",
          PRICE_BASE = "_Z"), start = "2000")
      }
      mine <- by_year(rows, co); oecd <- by_year(rows, "OECD")
      cmp  <- if (!is.null(cc) && cc != co) by_year(rows, cc) else NULL
      years <- sort(unique(c(mine$years, oecd$years, if (!is.null(cmp)) cmp$years)))
      pick <- function(s) s$values[match(years, s$years)]
      series <- list(list(label = area_label(co), data = pick(mine), color = HL_COLOR))
      if (!is.null(cmp) && length(cmp$years))
        series <- c(series, list(list(label = area_label(cc), data = pick(cmp), color = CMP_COLOR)))
      if (length(oecd$years))
        series <- c(series, list(list(label = "OECD average", data = pick(oecd), color = "#003865")))
      lineChart(years, series, list(unit = "(index)"))
    })

    # sal_sta_rel: PERS_QUAL_LEV (2: TYP/TYP_EXP) — TYP_EXP has data; TYP returns no records.
    # PERS_EXP_LEV: only EXP15 has data across all levels (EXP0/EXP10 empty everywhere,
    # EXPMAX secondary-only — verified live), so no experience toggle.
    # MEASURE (2) — pin SAL_STA_REL_TER; UNIT_MEASURE (2) — pin FCTR_EARN_FT_TER
    output$ch_d3_sta_rel <- renderChart({
      lev <- input[["d3-staRel-lev"]] %||% "ISCED11_24"
      rows <- fetch_data("sal_sta_rel", list(
        MEASURE = "SAL_STA_REL_TER", UNIT_MEASURE = "FCTR_EARN_FT_TER",
        EDUCATION_LEV = lev, PERS_QUAL_LEV = "TYP_EXP", PERS_EXP_LEV = "EXP15"), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "ratio", decimals = 2), country = rv$country, country2 = rv$country2)
    })

    # sal_sta_change: MEASURE (2), UNIT_MEASURE (2), STATISTICAL_OPERATION (2: OBS/MEAN)
    # RANGE uses OBS; YRTOP uses MEAN (verified live — YRTOP returns no data with OBS)
    # PERS_QUAL_LEV (2: TYP/MIN) — pin TYP; PERS_EXP_LEV: [pinned] EXPMAX
    output$ch_d3_chg <- renderChart({
      view <- input[["d3-chg-view"]] %||% "range"
      rows <- fetch_data("sal_sta_change", list(
        MEASURE = if (view == "range") "SAL_STA_COM_RANGE" else "SAL_STA_COM_YRTOP",
        UNIT_MEASURE = if (view == "range") "FCTR_SAL_EXP0" else "Y",
        STATISTICAL_OPERATION = if (view == "range") "OBS" else "MEAN",
        EDUCATION_LEV = "ISCED11_24",
        PERS_QUAL_LEV = "TYP"), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      unit <- if (view == "range") "ratio" else "years"
      barH(items, list(unit = unit, decimals = if (view == "range") 2 else 0),
           country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["D3"]] <<- list(
    title = "Teachers’ Salaries",
    subtitle = paste("What do teachers earn?",
      "Compare statutory salaries by experience level, actual earnings,",
      "pay relative to other graduates, salary trajectories, and long-run trends."),
    ui = ui, server = server
  )
})

# ── D4: School Heads ─────────────────────────────────────────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_d4_sta", "School heads’ statutory salary range", kicker = "Statutory Salaries",
          note = "USD PPP, full-time school heads, minimum and maximum of scale, public institutions",
          source = paste0(SRC, " — sal_head_sta"), height = 1000,
          controls = pbtn_group("d4-sta-lev",
            list(c("ISCED11_1", "Primary"), c("ISCED11_24", "Lower secondary (general)"), c("ISCED11_34", "Upper secondary (general)")),
            "ISCED11_24")),
        panel("ch_d4_act", "Actual salaries of school heads by country", kicker = "Actual Salaries",
          note = "USD PPP, full-time school heads aged 25–64, public institutions",
          source = paste0(SRC, " — sal_head_act"), height = 1000,
          controls = pbtn_group("d4-act-lev",
            list(c("ISCED11_1", "Primary"), c("ISCED11_24", "Lower secondary (general)"), c("ISCED11_34", "Upper secondary (general)")),
            "ISCED11_24"))
      )
    )
  }

  server <- function(input, output, session, rv) {

    # sal_head_sta: MEASURE (2) — pin SAL_STA; UNIT_MEASURE (3) — pin USD_PPP
    # STATISTICAL_OPERATION (3: MAX/MIN/OBS) — fetch MIN and MAX for range
    # PERS_QUAL_LEV: [pinned] MIN; PERS_EXP_LEV: [pinned] _T
    output$ch_d4_sta <- renderChart({
      lev <- input[["d4-sta-lev"]] %||% "ISCED11_24"
      r_min <- fetch_data("sal_head_sta", list(
        MEASURE = "SAL_STA", UNIT_MEASURE = "USD_PPP",
        STATISTICAL_OPERATION = "MIN", EDUCATION_LEV = lev), start = "2015")
      r_max <- fetch_data("sal_head_sta", list(
        MEASURE = "SAL_STA", UNIT_MEASURE = "USD_PPP",
        STATISTICAL_OPERATION = "MAX", EDUCATION_LEV = lev), start = "2015")
      m_min <- latest_by_area(r_min); m_max <- latest_by_area(r_max)

      all_codes <- unique(c(m_min$code, m_max$code))
      sorted <- sort_items(data.frame(code = all_codes,
                                      value = lba_pick(m_max, all_codes), stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      codes  <- sorted$code

      groupedH(labels, list(
        list(label = "Minimum of scale", data = lba_pick(m_min, codes), color = PALETTE[1], years = lba_years(m_min, codes)),
        list(label = "Maximum of scale", data = lba_pick(m_max, codes), color = PALETTE[2], years = lba_years(m_max, codes))
      ), list(unit = "USD PPP", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    # sal_head_act: UNIT_MEASURE (2) — pin USD_PPP; AGE (5) — pin Y25T64; SEX (3) — pin _T
    output$ch_d4_act <- renderChart({
      lev <- input[["d4-act-lev"]] %||% "ISCED11_24"
      rows <- fetch_data("sal_head_act", list(
        UNIT_MEASURE = "USD_PPP", EDUCATION_LEV = lev, AGE = "Y25T64", SEX = "_T"), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "USD PPP", decimals = 0), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["D4"]] <<- list(
    title = "School Heads",
    subtitle = paste("What do school principals earn?",
      "Explore the statutory salary range and actual pay of school heads",
      "across OECD countries and education levels."),
    ui = ui, server = server
  )
})

# ── D5: Teaching & Instruction Time ──────────────────────────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_d5_sta", "Statutory net teaching hours per year", kicker = "Statutory Teaching Time",
          note = "Hours per year, full-time teachers, public institutions",
          source = paste0(SRC, " — teach_time_sta"), height = 1000,
          controls = pbtn_group("d5-sta-lev",
            list(c("ISCED11_1", "Primary"), c("ISCED11_24", "Lower secondary (general)"), c("ISCED11_34", "Upper secondary (general)")),
            "ISCED11_1")),
        panel("ch_d5_act", "Actual teaching hours per year", kicker = "Actual Teaching Time",
          note = "Hours per year, full-time teachers, public institutions",
          source = paste0(SRC, " — teach_time_act"), height = 1000,
          controls = pbtn_group("d5-act-lev",
            list(c("ISCED11_1", "Primary"), c("ISCED11_24", "Lower secondary (general)"), c("ISCED11_34", "Upper secondary (general)")),
            "ISCED11_1"))
      ),
      panel("ch_d5_instr", "Compulsory instruction time — primary vs lower secondary (general)", kicker = "Instruction Time",
        note = "Hours per year, compulsory curriculum, public institutions",
        source = paste0(SRC, " — instr_time"), height = 1000),
      panel("ch_d5_subj", "Instruction time by subject — highlight country", kicker = "Subjects",
        note = tagList("% of compulsory instruction time, public institutions; one reference year, including flexible timetables and student/school choices. ",
          textOutput("d5_subj_coverage", inline = TRUE)),
        source = paste0(SRC, " — instr_time_subj"), height = 1000,
        controls = pbtn_group("d5-subj-lev", list(c("ISCED11_1", "Primary"),
          c("ISCED11_24", "Lower secondary (general)")), "ISCED11_1")),
      panel("ch_d5_ttrend", "Statutory teaching hours since 2000", kicker = "Teaching Time Trend",
        note = "Hours per year, full-time teachers, public institutions — no OECD aggregate is published for this series",
        source = paste0(SRC, " — teach_time_trend"), height = 340,
        controls = pbtn_group("d5-ttrend-lev",
          list(c("ISCED11_1", "Primary"), c("ISCED11_24", "Lower secondary (general)"), c("ISCED11_34", "Upper secondary (general)")),
          "ISCED11_1"))
    )
  }

  server <- function(input, output, session, rv) {

    # teach_time_sta: MEASURE (3) — pin WKT_STA_TCH; UNIT_MEASURE (3) — pin H_Y
    # EDUCATION_LEV (6 codes) — toggle; all other dims single-code (auto-pinned)
    output$ch_d5_sta <- renderChart({
      lev <- input[["d5-sta-lev"]] %||% "ISCED11_1"
      rows <- fetch_data("teach_time_sta", list(
        MEASURE = "WKT_STA_TCH", UNIT_MEASURE = "H_Y", EDUCATION_LEV = lev), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "hrs/yr", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    # teach_time_act: all dims single-code except EDUCATION_LEV (6 codes)
    output$ch_d5_act <- renderChart({
      lev <- input[["d5-act-lev"]] %||% "ISCED11_1"
      rows <- fetch_data("teach_time_act", list(EDUCATION_LEV = lev), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "hrs/yr", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    # instr_time: UNIT_MEASURE (2) — pin H_Y; EDUCATION_LEV (4) — fetch 2 levels
    # SUBJ_TYPE (3) — pin COMPUL; AGE: [pinned] _Z
    output$ch_d5_instr <- renderChart({
      r_pri <- fetch_data("instr_time", list(
        UNIT_MEASURE = "H_Y", EDUCATION_LEV = "ISCED11_1", SUBJ_TYPE = "COMPUL"), start = "2015")
      r_low <- fetch_data("instr_time", list(
        UNIT_MEASURE = "H_Y", EDUCATION_LEV = "ISCED11_24", SUBJ_TYPE = "COMPUL"), start = "2015")
      m_pri <- latest_by_area(r_pri); m_low <- latest_by_area(r_low)

      all_codes <- unique(c(m_pri$code, m_low$code))
      sorted <- sort_items(data.frame(code = all_codes,
                                      value = lba_pick(m_pri, all_codes), stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      codes  <- sorted$code

      groupedH(labels, list(
        list(label = "Primary",         data = lba_pick(m_pri, codes), color = PALETTE[1], years = lba_years(m_pri, codes)),
        list(label = "Lower secondary (general)", data = lba_pick(m_low, codes), color = PALETTE[2], years = lba_years(m_low, codes))
      ), list(unit = "hrs/yr", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    # instr_time_subj: all dims single-code except EDUCATION_LEV (2) and SUBJ_TYPE (17)
    # Fetch for highlight country, primary level, all subjects (wildcard SUBJ_TYPE), then
    # group by SUBJ_TYPE and pick the most recent year per subject (all rows share one country,
    # so latest_by_area — which keys on REF_AREA — doesn't apply here).
    output$ch_d5_subj <- renderChart({
      lev <- input[["d5-subj-lev"]] %||% "ISCED11_1"
      # audit-wildcard: SUBJ_TYPE (one bar per subject)
      rows <- fetch_data("instr_time_subj", list(EDUCATION_LEV = lev), start = "2015")
      by_subj <- compulsory_subject_rows(rows, rv$country)
      if (!nrow(by_subj)) stop(paste0("No subject data for ", area_label(rv$country), " at the selected level."))

      lbl <- if (!is.null(by_subj$SUBJ_TYPE_LABEL)) by_subj$SUBJ_TYPE_LABEL else by_subj$SUBJ_TYPE
      lbl[is.na(lbl) | !nzchar(lbl)] <- by_subj$SUBJ_TYPE[is.na(lbl) | !nzchar(lbl)]

      items <- data.frame(code = by_subj$SUBJ_TYPE, label = lbl, value = by_subj$.val,
                          year = by_subj$TIME_PERIOD, stringsAsFactors = FALSE)
      items <- items[order(-items$value), , drop = FALSE]

      barH(items, list(unit = "%", decimals = 1, max = 100), country = rv$country, country2 = rv$country2)
    })

    output$d5_subj_coverage <- renderStat({
      lev <- input[["d5-subj-lev"]] %||% "ISCED11_1"
      # audit-wildcard: SUBJ_TYPE (counts the subjects shown in the chart above)
      rows <- fetch_data("instr_time_subj", list(EDUCATION_LEV = lev), start = "2015")
      subjects <- compulsory_subject_rows(rows, rv$country)
      if (!nrow(subjects)) "No reported subjects for this selection." else
        paste0("Published subject shares for ",
          unique(subjects$TIME_PERIOD)[1], ". Missing subjects are not zero.")
    })

    output$ch_d5_ttrend <- renderChart({
      lev <- input[["d5-ttrend-lev"]] %||% "ISCED11_1"
      co <- rv$country; cc <- rv$country2
      # teach_time_trend: all dims single-code except EDUCATION_LEV (4: incl. ISCED11_02)
      # MEASURE: [pinned] WKT_STA_TCH; UNIT_MEASURE: [pinned] H_Y
      # INST_TYPE_EDU: [pinned] INST_EDU_PUB; PERS_TYPE: [pinned] TE
      rows <- fetch_data("teach_time_trend", list(EDUCATION_LEV = lev), start = "2000")
      mine <- by_year(rows, co); oecd <- by_year(rows, "OECD")
      cmp  <- if (!is.null(cc) && cc != co) by_year(rows, cc) else NULL
      years <- sort(unique(c(mine$years, oecd$years, if (!is.null(cmp)) cmp$years)))
      pick <- function(s) s$values[match(years, s$years)]
      series <- list(list(label = area_label(co), data = pick(mine), color = HL_COLOR))
      if (!is.null(cmp) && length(cmp$years))
        series <- c(series, list(list(label = area_label(cc), data = pick(cmp), color = CMP_COLOR)))
      if (length(oecd$years))
        series <- c(series, list(list(label = "OECD average", data = pick(oecd), color = "#003865")))
      lineChart(years, series, list(unit = "hrs/yr", min = 0))
    })
  }

  PAGES[["D5"]] <<- list(
    title = "Teaching & Instruction Time",
    subtitle = paste("How many hours do teachers teach and students learn?",
      "Explore statutory and actual teaching hours, total instruction time,",
      "how time is split across subjects, and long-run trends in statutory teaching hours."),
    ui = ui, server = server
  )
})

# ── D6: The School Year ───────────────────────────────────────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel", div(class = "panel-head",
        div(h3(class = "panel-title", "Education level and reporting areas"),
          p("These selections apply to starting ages, grades and instruction days.")),
        pbtn_group("d6-lev",
          list(c("ISCED11_1", "Primary"), c("ISCED11_24", "Lower secondary (general)"), c("ISCED11_34", "Upper secondary (general)")),
          "ISCED11_1"),
        pbtn_group("d6-areas", list(c("systems", "National and Belgian/UK systems"),
          c("all", "All reporting areas")), "systems"))),
      panel("ch_d6_age", "Theoretical starting age of the selected education level", kicker = "Starting Age",
        note = "Years of age; public institutions; level and reporting areas set above",
        source = paste0(SRC, " — school_org"), height = 1000),
      div(class = "panel-grid",
        panel("ch_d6_gra", "Number of compulsory grades at the selected education level", kicker = "Number of Grades",
          note = "Grades; public institutions; level and reporting areas set above",
          source = paste0(SRC, " — school_org"), height = 1000),
        panel("ch_d6_days", "Instruction days per year at the selected education level", kicker = "Instruction Days",
          note = "Days per year; compulsory curriculum; public institutions; level and reporting areas set above",
          source = paste0(SRC, " — school_org"), height = 1000)
      )
    )
  }

  server <- function(input, output, session, rv) {

    # school_org: MEASURE (3) — pin INT_AGE; UNIT_MEASURE (3) — pin Y; EDUCATION_LEV (3) — toggle
    # INST_TYPE_EDU: [pinned] INST_EDU_PUB; AGE: [pinned] _Z; SUBJ_TYPE: [pinned] COMPUL
    # 137 areas include ~90 subnational regions (CA10, ES11, GB-ENG…) — filter to
    # ^[A-Z]{3}$ to keep national codes and Belgian communities (BFL/BFR)
    output$ch_d6_age <- renderChart({
      lev <- input[["d6-lev"]] %||% "ISCED11_1"
      rows <- fetch_data("school_org", list(
        MEASURE = "INT_AGE", UNIT_MEASURE = "Y", EDUCATION_LEV = lev), start = "2015")
      lat <- latest_by_area(rows)
      if ((input[["d6-areas"]] %||% "systems") == "systems")
        lat <- lat[grepl("^[A-Z]{3}$", lat$code), , drop = FALSE]
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "years of age", decimals = 0, dots = TRUE, fit_rows = TRUE), country = rv$country, country2 = rv$country2)
    })

    output$ch_d6_gra <- renderChart({
      lev <- input[["d6-lev"]] %||% "ISCED11_1"
      rows <- fetch_data("school_org", list(
        MEASURE = "INT_GRA", UNIT_MEASURE = "GRDS", EDUCATION_LEV = lev), start = "2015")
      lat <- latest_by_area(rows)
      if ((input[["d6-areas"]] %||% "systems") == "systems")
        lat <- lat[grepl("^[A-Z]{3}$", lat$code), , drop = FALSE]
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "grades", decimals = 0, fit_rows = TRUE), country = rv$country, country2 = rv$country2)
    })

    output$ch_d6_days <- renderChart({
      lev <- input[["d6-lev"]] %||% "ISCED11_1"
      rows <- fetch_data("school_org", list(
        MEASURE = "INT_TIME", UNIT_MEASURE = "D_Y", EDUCATION_LEV = lev), start = "2015")
      lat <- latest_by_area(rows)
      if ((input[["d6-areas"]] %||% "systems") == "systems")
        lat <- lat[grepl("^[A-Z]{3}$", lat$code), , drop = FALSE]
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "days/yr", decimals = 0, fit_rows = TRUE), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["D6"]] <<- list(
    title = "The School Year",
    subtitle = paste("How is the school year structured across OECD countries?",
      "Explore the theoretical starting age of each education level, the number of grades,",
      "and the number of instruction days per year, from primary through upper secondary."),
    ui = ui, server = server
  )
})
