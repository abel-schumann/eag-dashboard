# Chapter D — Teachers, the learning environment and the organisation of schools.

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

SCHOOL_LEVELS <- list(c("ISCED11_1", "Primary"), c("ISCED11_24", "Lower secondary"),
  c("ISCED11_34", "Upper secondary"))
TEACHING_LEVELS <- c(list(c("ISCED11_02", "Pre-primary")), SCHOOL_LEVELS)
USD_PPP_NOTE <- "in USD converted using PPPs"

# ── D1: Class size and student–teacher ratios ────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_d1_cls", "Average class size", kicker = "Class size",
          note = "Average number of students per class, public and private institutions",
          source = paste0(SRC, " — average class size"), height = 1000,
          controls = pbtn_group("d1-cls-lev",
            list(c("ISCED11_1", "Primary"), c("ISCED11_2", "Lower secondary")),
            "ISCED11_1")),
        panel("ch_d1_str", "Ratio of students to teaching staff", kicker = "Student–teacher ratio",
          note = "Number of students per teacher, in full-time equivalents, public and private institutions",
          source = paste0(SRC, " — ratio of students to teaching staff"), height = 1000,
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
      barH(latest_by_area(rows), list(unit = "students", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    output$ch_d1_str <- renderChart({
      lev <- input[["d1-str-lev"]] %||% "ISCED11_1"
      rows <- fetch_data("stu_teacher_ratio", list(EDUCATION_LEV = lev, INST_TYPE_EDU = "INST_EDU"), start = "2015")
      barH(latest_by_area(rows), list(unit = "students per teacher", decimals = 1), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["D1"]] <<- list(
    title = "Class size and student–teacher ratios",
    subtitle = paste("How many students share a class or a teacher?",
      "Compare average class sizes in primary and lower secondary education,",
      "and the number of students per teacher from primary to tertiary education."),
    ui = ui, server = server
  )
})

# ── D2: The teaching workforce ───────────────────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_d2_fem", "Share of women among teachers", kicker = "Gender",
          note = "Women as a share of all teachers at the selected level (%); academic staff at tertiary level",
          source = paste0(SRC, " — teachers by gender"), height = 1000,
          controls = pbtn_group("d2-fem-lev",
            list(c("ISCED11_1", "Primary"), c("ISCED11_2", "Lower secondary"),
                 c("ISCED11_3", "Upper secondary"), c("ISCED11_5T8", "Tertiary")),
            "ISCED11_1")),
        panel("ch_d2_age", "Age distribution of teachers", kicker = "Age",
          note = "Distribution of teachers at the selected level by age group (%)",
          source = paste0(SRC, " — teachers by age"), height = 1000,
          controls = pbtn_group("d2-age-lev",
            list(c("ISCED11_1", "Primary"), c("ISCED11_2", "Lower secondary"), c("ISCED11_3", "Upper secondary")),
            "ISCED11_1"))
      )
    )
  }

  server <- function(input, output, session, rv) {

    # teacher_gender: SEX has 2 codes (F/M) — pin SEX = F; AGE has 14 codes — pin AGE = _T.
    output$ch_d2_fem <- renderChart({
      lev <- input[["d2-fem-lev"]] %||% "ISCED11_1"
      rows <- fetch_data("teacher_gender", list(EDUCATION_LEV = lev, SEX = "F", AGE = "_T"), start = "2015")
      barH(latest_by_area(rows), list(unit = "%", max = 100, decimals = 1, ref_line = 50), country = rv$country, country2 = rv$country2)
    })

    # teacher_age: three non-overlapping published age bands, one common year per country,
    # sorted by the share aged 50 and over.
    output$ch_d2_age <- renderChart({
      lev <- input[["d2-age-lev"]] %||% "ISCED11_1"
      r_lt30 <- fetch_data("teacher_age", list(EDUCATION_LEV = lev, SEX = "_T", AGE = "Y_LT30"), start = "2015")
      r_3049 <- fetch_data("teacher_age", list(EDUCATION_LEV = lev, SEX = "_T", AGE = "Y30T49"), start = "2015")
      r_ge50 <- fetch_data("teacher_age", list(EDUCATION_LEV = lev, SEX = "_T", AGE = "Y_GE50"), start = "2015")
      parts <- common_latest(list(r_lt30, r_3049, r_ge50))
      m_lt30 <- parts[[1]]; m_3049 <- parts[[2]]; m_ge50 <- parts[[3]]
      all_codes <- unique(c(m_ge50$code, m_3049$code, m_lt30$code))
      sorted <- sort_items(data.frame(code = all_codes,
                                      value = lba_pick(m_ge50, all_codes), stringsAsFactors = FALSE))
      codes <- sorted$code
      stackedH(vapply(codes, area_label, character(1)), list(
        list(label = "Under 30",    data = lba_pick(m_lt30, codes), color = PALETTE[1], years = lba_years(m_lt30, codes)),
        list(label = "30-49",       data = lba_pick(m_3049, codes), color = PALETTE[3], years = lba_years(m_3049, codes)),
        list(label = "50 and over", data = lba_pick(m_ge50, codes), color = PALETTE[4], years = lba_years(m_ge50, codes))
      ), list(unit = "%", max = 100), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["D2"]] <<- list(
    title = "The teaching workforce",
    subtitle = paste("Who are the teachers? Compare the share of women in the teaching profession",
      "and the age profile of teachers at each level of education."),
    ui = ui, server = server
  )
})

# ── D3: Salaries of teachers and school heads ────────────────────
local({

  ui <- function() {
    tagList(
      panel("ch_d3_sta", "Teachers' statutory salaries at different points in their career", kicker = "Statutory salaries",
        note = paste("Annual statutory salaries of lower secondary teachers in general programmes with the most prevalent qualification, public institutions,", USD_PPP_NOTE),
        source = paste0(SRC, " — teachers' statutory salaries"), height = 1300),
      div(class = "panel-grid",
        panel("ch_d3_act", "Teachers' actual salaries", kicker = "Actual salaries",
          note = paste("Average annual actual salaries of teachers aged 25-64 in general programmes, public institutions,", USD_PPP_NOTE),
          source = paste0(SRC, " — teachers' actual salaries"), height = 1000,
          controls = tagList(
            pbtn_group("d3-act-lev", SCHOOL_LEVELS, "ISCED11_24"),
            pbtn_group("d3-act-sex", list(c("_T", "Total"), c("F", "Women"), c("M", "Men")), "_T")))
      ),
      div(class = "panel-grid",
        panel("ch_d3_rel", "Teachers' actual salaries relative to the earnings of tertiary-educated workers", kicker = "Relative salaries",
          note = "Ratio of the actual salaries of lower secondary teachers (general programmes, aged 25-64) to the earnings of full-time, full-year workers aged 25-64 with tertiary education",
          source = paste0(SRC, " — teachers' salaries relative to workers' earnings"), height = 1000),
        panel("ch_d3_chg", "How much statutory salaries rise over a teaching career", kicker = "Salary progression",
          note = paste("Lower secondary teachers in general programmes with the most prevalent qualification, public institutions.",
            "The ratio compares the salary at the top of the scale with the starting salary (for example, 1.5 means the top salary is 50% higher);",
            "the number of years is the time it takes to progress from the starting salary to the top of the scale."),
          source = paste0(SRC, " — change in teachers' statutory salaries over the career"), height = 1000,
          controls = pbtn_group("d3-chg-view",
            list(c("range", "Top salary relative to starting salary"), c("years", "Years to reach the top of the scale")),
            "range"))
      ),
      div(class = "panel-grid",
        panel("ch_d3_head_sta", "School heads' statutory salaries", kicker = "School heads",
          note = paste("Minimum and maximum annual statutory salaries of school heads at the selected level, public institutions,", USD_PPP_NOTE),
          source = paste0(SRC, " — school heads' statutory salaries"), height = 1000,
          controls = pbtn_group("d3-head-sta-lev", SCHOOL_LEVELS, "ISCED11_24")),
        panel("ch_d3_head_act", "School heads' actual salaries", kicker = "School heads",
          note = paste("Average annual actual salaries of school heads aged 25-64 at the selected level, public institutions,", USD_PPP_NOTE),
          source = paste0(SRC, " — school heads' actual salaries"), height = 1000,
          controls = pbtn_group("d3-head-act-lev", SCHOOL_LEVELS, "ISCED11_24"))
      )
    )
  }

  server <- function(input, output, session, rv) {

    # sal_statutory: most prevalent qualification (TYP); three points on the salary scale.
    output$ch_d3_sta <- renderChart({
      pick <- function(exp) latest_by_area(fetch_data("sal_statutory", list(
        UNIT_MEASURE = "USD_PPP", EDUCATION_LEV = "ISCED11_24",
        PERS_QUAL_LEV = "TYP", PERS_EXP_LEV = exp), start = "2015"))
      m0 <- pick("EXP0"); m15 <- pick("EXP15"); mmax <- pick("EXPMAX")
      all_codes <- unique(c(m0$code, m15$code, mmax$code))
      sorted <- sort_items(data.frame(code = all_codes,
                                      value = lba_pick(m15, all_codes), stringsAsFactors = FALSE))
      codes <- sorted$code
      groupedH(vapply(codes, area_label, character(1)), list(
        list(label = "Starting salary",               data = lba_pick(m0, codes),   color = PALETTE[3], years = lba_years(m0, codes)),
        list(label = "After 15 years of experience",  data = lba_pick(m15, codes),  color = PALETTE[1], years = lba_years(m15, codes)),
        list(label = "Top of the salary scale",       data = lba_pick(mmax, codes), color = PALETTE[2], years = lba_years(mmax, codes))
      ), list(unit = "USD", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    output$ch_d3_act <- renderChart({
      lev <- input[["d3-act-lev"]] %||% "ISCED11_24"
      sex <- input[["d3-act-sex"]] %||% "_T"
      rows <- fetch_data("sal_actual", list(
        UNIT_MEASURE = "USD_PPP", EDUCATION_LEV = lev, AGE = "Y25T64", SEX = sex), start = "2015")
      barH(latest_by_area(rows), list(unit = "USD", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    output$ch_d3_rel <- renderChart({
      rows <- fetch_data("sal_act_rel", list(
        MEASURE = "SAL_ACT_REL_TER", UNIT_MEASURE = "FCTR_EARN_FT_TER",
        EDUCATION_LEV = "ISCED11_24", AGE = "Y25T64", SEX = "_T"), start = "2015")
      barH(latest_by_area(rows), list(unit = "", decimals = 2, ref_line = 1), country = rv$country, country2 = rv$country2)
    })

    # sal_sta_change: the ratio uses OBS, years to the top use MEAN (YRTOP has no OBS data).
    output$ch_d3_chg <- renderChart({
      view <- input[["d3-chg-view"]] %||% "range"
      rows <- fetch_data("sal_sta_change", list(
        MEASURE = if (view == "range") "SAL_STA_COM_RANGE" else "SAL_STA_COM_YRTOP",
        UNIT_MEASURE = if (view == "range") "FCTR_SAL_EXP0" else "Y",
        STATISTICAL_OPERATION = if (view == "range") "OBS" else "MEAN",
        EDUCATION_LEV = "ISCED11_24",
        PERS_QUAL_LEV = "TYP"), start = "2015")
      barH(latest_by_area(rows), list(unit = if (view == "range") "" else "years",
                                      decimals = if (view == "range") 2 else 0),
           country = rv$country, country2 = rv$country2)
    })

    # sal_head_sta: minimum and maximum of the statutory salary scale.
    output$ch_d3_head_sta <- renderChart({
      lev <- input[["d3-head-sta-lev"]] %||% "ISCED11_24"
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
      codes <- sorted$code
      groupedH(vapply(codes, area_label, character(1)), list(
        list(label = "Minimum salary", data = lba_pick(m_min, codes), color = PALETTE[3], years = lba_years(m_min, codes)),
        list(label = "Maximum salary", data = lba_pick(m_max, codes), color = PALETTE[2], years = lba_years(m_max, codes))
      ), list(unit = "USD", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    output$ch_d3_head_act <- renderChart({
      lev <- input[["d3-head-act-lev"]] %||% "ISCED11_24"
      rows <- fetch_data("sal_head_act", list(
        UNIT_MEASURE = "USD_PPP", EDUCATION_LEV = lev, AGE = "Y25T64", SEX = "_T"), start = "2015")
      barH(latest_by_area(rows), list(unit = "USD", decimals = 0), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["D3"]] <<- list(
    title = "Salaries of teachers and school heads",
    subtitle = paste("What do teachers and school heads earn? Compare statutory and actual salaries,",
      "how teachers' pay compares with the earnings of other tertiary-educated workers,",
      "how much salaries rise over a teaching career, and the salaries of school heads."),
    ui = ui, server = server
  )
})

# ── D4: Teaching time ────────────────────────────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_d4_sta", "Statutory teaching time", kicker = "Statutory teaching time",
          note = "Annual net statutory teaching time of teachers at the selected level, public institutions (hours per year)",
          source = paste0(SRC, " — teachers' statutory teaching and working time"), height = 1000,
          controls = pbtn_group("d4-sta-lev", TEACHING_LEVELS, "ISCED11_1")),
        panel("ch_d4_act", "Actual teaching time", kicker = "Actual teaching time",
          note = "Average annual actual teaching time of teachers at the selected level, public institutions (hours per year)",
          source = paste0(SRC, " — teachers' actual teaching time"), height = 1000,
          controls = pbtn_group("d4-act-lev", TEACHING_LEVELS, "ISCED11_1"))
      ),
      panel("ch_d4_levels", "Statutory teaching time by level of education", kicker = "Levels of education",
        note = tagList("Annual net statutory teaching time, public institutions (hours per year): ",
                       countries_and_oecd()),
        source = paste0(SRC, " — teachers' statutory teaching and working time"), height = 420),
      panel("ch_d4_work", "Teaching time and working time", kicker = "Working time",
        note = "Statutory teaching time, working time required at school and total statutory working time of teachers at the selected level, public institutions (hours per year)",
        source = paste0(SRC, " — teachers' statutory teaching and working time"), height = 1300,
        controls = pbtn_group("d4-work-lev", TEACHING_LEVELS, "ISCED11_24"))
    )
  }

  server <- function(input, output, session, rv) {

    sta_time <- function(measure, lev) systems_only(latest_by_area(fetch_data("teach_time_sta",
      list(MEASURE = measure, UNIT_MEASURE = "H_Y", EDUCATION_LEV = lev), start = "2015")))

    output$ch_d4_sta <- renderChart({
      barH(sta_time("WKT_STA_TCH", input[["d4-sta-lev"]] %||% "ISCED11_1"),
        list(unit = "hours", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    output$ch_d4_act <- renderChart({
      lev <- input[["d4-act-lev"]] %||% "ISCED11_1"
      rows <- fetch_data("teach_time_act", list(EDUCATION_LEV = lev), start = "2015")
      barH(systems_only(latest_by_area(rows)), list(unit = "hours", decimals = 0),
        country = rv$country, country2 = rv$country2)
    })

    output$ch_d4_work <- renderChart({
      lev <- input[["d4-work-lev"]] %||% "ISCED11_24"
      m_tch <- sta_time("WKT_STA_TCH", lev); m_wks <- sta_time("WKT_STA_WKS", lev); m_wkt <- sta_time("WKT_STA_WKT", lev)
      codes <- sort_items(m_tch)$code
      groupedH(vapply(codes, area_label, character(1)), list(
        list(label = "Teaching time", data = lba_pick(m_tch, codes), color = PALETTE[1], years = lba_years(m_tch, codes)),
        list(label = "Working time required at school", data = lba_pick(m_wks, codes), color = PALETTE[3], years = lba_years(m_wks, codes)),
        list(label = "Total statutory working time", data = lba_pick(m_wkt, codes), color = PALETTE[4], years = lba_years(m_wkt, codes))
      ), list(unit = "hours", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    output$ch_d4_levels <- renderChart({
      keys <- vapply(TEACHING_LEVELS, `[[`, character(1), 1)
      latest <- stats::setNames(lapply(keys, function(l) sta_time("WKT_STA_TCH", l)), keys)
      series <- country_series(keys, latest, rv$country, rv$country2, avg_first = FALSE)
      series <- Filter(function(s) any(is.finite(s$data)), series)
      if (!length(series)) stop("No data for this selection")
      groupedH(vapply(TEACHING_LEVELS, `[[`, character(1), 2), series,
        list(unit = "hours", decimals = 0), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["D4"]] <<- list(
    title = "Teaching time",
    subtitle = paste("How many hours do teachers teach? Compare statutory and actual teaching time,",
      "how teaching fits into teachers' total working time, and how teaching time changes",
      "from pre-primary to upper secondary education."),
    ui = ui, server = server
  )
})

# ── D5: Instruction time ─────────────────────────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_d5_total", "Total compulsory instruction time in primary and lower secondary education",
          kicker = "Total instruction time",
          note = "Total number of hours of compulsory instruction over primary and lower secondary general education, public institutions",
          source = paste0(SRC, " — instruction time"), height = 1000),
        panel("ch_d5_instr", "Annual compulsory instruction time", kicker = "Instruction time per year",
          note = "Hours of compulsory instruction per year in primary and in lower secondary general education, public institutions",
          source = paste0(SRC, " — instruction time"), height = 1000)
      ),
      panel("ch_d5_subj", "Instruction time by subject", kicker = "Subjects",
        note = tagList("Share of compulsory instruction time devoted to each subject, public institutions (%): ",
                       countries_and_oecd()),
        source = paste0(SRC, " — instruction time per subject"), height = 640,
        controls = pbtn_group("d5-subj-lev", list(c("ISCED11_1", "Primary"),
          c("ISCED11_24", "Lower secondary")), "ISCED11_1"))
    )
  }

  server <- function(input, output, session, rv) {

    output$ch_d5_total <- renderChart({
      rows <- fetch_data("instr_time", list(
        UNIT_MEASURE = "H", EDUCATION_LEV = "ISCED11_1_2", SUBJ_TYPE = "COMPUL"), start = "2015")
      barH(systems_only(latest_by_area(rows)), list(unit = "hours", decimals = 0),
        country = rv$country, country2 = rv$country2)
    })

    output$ch_d5_instr <- renderChart({
      pick <- function(lev) systems_only(latest_by_area(fetch_data("instr_time", list(
        UNIT_MEASURE = "H_Y", EDUCATION_LEV = lev, SUBJ_TYPE = "COMPUL"), start = "2015")))
      m_pri <- pick("ISCED11_1"); m_low <- pick("ISCED11_24")
      all_codes <- unique(c(m_pri$code, m_low$code))
      sorted <- sort_items(data.frame(code = all_codes,
                                      value = lba_pick(m_pri, all_codes), stringsAsFactors = FALSE))
      codes <- sorted$code
      groupedH(vapply(codes, area_label, character(1)), list(
        list(label = "Primary",         data = lba_pick(m_pri, codes), color = PALETTE[1], years = lba_years(m_pri, codes)),
        list(label = "Lower secondary", data = lba_pick(m_low, codes), color = PALETTE[2], years = lba_years(m_low, codes))
      ), list(unit = "hours", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    # One reference year per area; subjects a country does not report are left empty.
    output$ch_d5_subj <- renderChart({
      lev <- input[["d5-subj-lev"]] %||% "ISCED11_1"
      # audit-wildcard: SUBJ_TYPE (one row per subject)
      rows <- fetch_data("instr_time_subj", list(EDUCATION_LEV = lev), start = "2015")
      co <- rv$country; cc <- rv$country2
      areas <- c("OECD", if (is_country(co)) co, if (is_country(cc) && !identical(cc, co)) cc)
      per <- lapply(areas, function(a) tryCatch(compulsory_subject_rows(rows, a),
                                                  error = function(e) rows[0, , drop = FALSE]))
      subjects <- unique(unlist(lapply(per, function(r) r$SUBJ_TYPE)))
      if (!length(subjects)) stop("No data for this selection")
      label_of <- function(code) {
        r <- rows[rows$SUBJ_TYPE == code, , drop = FALSE]
        if ("SUBJ_TYPE_LABEL" %in% names(r) && nrow(r) && nzchar(r$SUBJ_TYPE_LABEL[1])) r$SUBJ_TYPE_LABEL[1] else code
      }
      value_of <- function(r, field) stats::setNames(r[[field]], r$SUBJ_TYPE)[subjects]
      series <- lapply(seq_along(areas), function(i) list(
        label = if (areas[i] == "OECD") "OECD average" else area_label(areas[i]),
        data = unname(as.numeric(value_of(per[[i]], ".val"))),
        years = unname(ifelse(is.na(value_of(per[[i]], "TIME_PERIOD")), "", value_of(per[[i]], "TIME_PERIOD"))),
        color = if (areas[i] == "OECD") AVG_COLOR else if (identical(areas[i], co)) HL_COLOR else CMP_COLOR,
        symbol = if (areas[i] == "OECD") "diamond" else "circle", size = if (areas[i] == "OECD") 13 else 12))
      o <- order_categories(series, co)
      series <- lapply(series, function(s) { s$data <- s$data[o]; s$years <- s$years[o]; s })
      dotH(vapply(subjects[o], label_of, character(1)), series, list(unit = "%", decimals = 1, label_width = 320,
           offset = TRUE, note = oecd_coverage_note(series, "subjects")),
           country = co, country2 = cc)
    })
  }

  PAGES[["D5"]] <<- list(
    title = "Instruction time",
    subtitle = paste("How much time do students spend in class? Compare total and annual compulsory instruction time",
      "in primary and lower secondary education, and how that time is divided between subjects."),
    ui = ui, server = server
  )
})

# ── D6: Organisation of compulsory education ─────────────────────
local({

  ui <- function() {
    tagList(
      panel("ch_d6_age", "Theoretical starting age of primary, lower secondary and upper secondary education",
        kicker = "Starting age",
        note = "Age at which students typically begin each level of compulsory general education, public institutions (years)",
        source = paste0(SRC, " — organisation of compulsory general education"), height = 1000),
      div(class = "panel-grid",
        panel("ch_d6_gra", "Number of grades", kicker = "Grades",
          note = "Number of grades at the selected level of compulsory general education, public institutions",
          source = paste0(SRC, " — organisation of compulsory general education"), height = 1000,
          controls = pbtn_group("d6-gra-lev", SCHOOL_LEVELS, "ISCED11_1")),
        panel("ch_d6_days", "Number of instruction days per school year", kicker = "Instruction days",
          note = "Number of days of instruction per school year at the selected level of compulsory general education, public institutions",
          source = paste0(SRC, " — organisation of compulsory general education"), height = 1000,
          controls = pbtn_group("d6-days-lev", SCHOOL_LEVELS, "ISCED11_1"))
      )
    )
  }

  server <- function(input, output, session, rv) {

    org <- function(measure, unit, lev) systems_only(latest_by_area(fetch_data("school_org", list(
      MEASURE = measure, UNIT_MEASURE = unit, EDUCATION_LEV = lev), start = "2015")))

    # One row per education system, one dot per level: shows where each level starts.
    output$ch_d6_age <- renderChart({
      keys <- vapply(SCHOOL_LEVELS, `[[`, character(1), 1)
      latest <- stats::setNames(lapply(keys, function(l) org("INT_AGE", "Y", l)), keys)
      codes <- unique(unlist(lapply(latest, function(m) m$code)))
      vals <- lapply(latest, function(m) lba_pick(m, codes))
      o <- order(vals[[1]], vals[[2]], vals[[3]], na.last = TRUE)
      codes <- codes[o]
      cols <- c(PALETTE[1], PALETTE[5], PALETTE[7])
      series <- lapply(seq_along(keys), function(i) list(label = SCHOOL_LEVELS[[i]][[2]],
        data = unname(lba_pick(latest[[i]], codes)), years = unname(lba_years(latest[[i]], codes)),
        color = cols[i], size = 11))
      dotH(vapply(codes, area_label, character(1)), series,
           list(unit = "years", decimals = 0, min = 3, max = 17),
           country = rv$country, country2 = rv$country2)
    })

    output$ch_d6_gra <- renderChart({
      barH(org("INT_GRA", "GRDS", input[["d6-gra-lev"]] %||% "ISCED11_1"),
        list(unit = "grades", decimals = 0), country = rv$country, country2 = rv$country2)
    })

    output$ch_d6_days <- renderChart({
      barH(org("INT_TIME", "D_Y", input[["d6-days-lev"]] %||% "ISCED11_1"),
        list(unit = "days", decimals = 0), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["D6"]] <<- list(
    title = "Organisation of compulsory education",
    subtitle = paste("How is compulsory general education organised? See at what age students typically start",
      "primary, lower secondary and upper secondary education, how many grades each level has,",
      "and how many days of instruction there are in a school year."),
    ui = ui, server = server
  )
})
