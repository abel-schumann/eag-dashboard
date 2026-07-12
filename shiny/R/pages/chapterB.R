# Chapter B — Students and the Learning Environment. Port of js/pages/chapterB.js.
# B1–B5 follow the same contract as R/pages/chapterA.R (page A1, the reference).

# ── B1: Enrolment Across the Life Course ─────────────────────────
local({
  FSRC <- paste0(SRC, " — enrol_rate")

  ui <- function() {
    tagList(
      panel("ch_b1_rate", "Enrolment rate by country and age group",
        kicker = "Enrolment Rate",
        note = "Percentage of population in the same age group enrolled in formal education",
        source = FSRC, height = 1000,
        controls = pbtn_group("b1-age", list(
          c("Y3T5",   "Ages 3–5 (early childhood)"),
          c("Y15T19", "Ages 15–19"),
          c("Y20T24", "Ages 20–24"),
          c("Y25T29", "Ages 25–29")
        ), "Y15T19")),
      panel("ch_b1_trend", "Enrolment rate over time — highlight country vs OECD",
        kicker = "Trend",
        note = "Percentage of population in the same age group enrolled in formal education",
        source = FSRC, height = 340,
        controls = pbtn_group("b1-trend-age", list(
          c("Y3T5",   "Ages 3–5"),
          c("Y15T19", "Ages 15–19"),
          c("Y20T24", "Ages 20–24"),
          c("Y25T29", "Ages 25–29")
        ), "Y15T19"))
    )
  }

  server <- function(input, output, session, rv) {

    # enrol_rate: SEX/EDUCATION_LEV pinned to totals; AGE toggled.
    output$ch_b1_rate <- renderChart({
      age <- input[["b1-age"]] %||% "Y15T19"
      rows <- fetch_data("enrol_rate", list(EDUCATION_LEV = "_T", SEX = "_T", AGE = age), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "%", max = 100, decimals = 1), country = rv$country, country2 = rv$country2)
    })

    # Trend: highlight country vs OECD (and compare, if set) — no EU average for this flow.
    output$ch_b1_trend <- renderChart({
      age <- input[["b1-trend-age"]] %||% "Y15T19"
      co <- rv$country; cc <- rv$country2
      rows <- fetch_data("enrol_rate",
        list(EDUCATION_LEV = "_T", SEX = "_T", AGE = age),
        start = "2000")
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

  PAGES[["B1"]] <<- list(
    title = "Enrolment Across the Life Course",
    subtitle = paste("Who is in education, and at what age?",
      "Compare enrolment rates from early childhood through adulthood across OECD countries,",
      "and track how participation has changed over time for the highlight country."),
    ui = ui, server = server
  )
})

# ── B2: Upper Secondary & VET ─────────────────────────────────────
local({

  ui <- function() {
    tagList(
      panel("ch_b2_dist", "Students in vocational programmes by education level",
        kicker = "VET Share",
        note = "Share of students in vocational programmes within each level (%)",
        source = paste0(SRC, " — derived from enrolment counts (enrol_counts)"), height = 1000,
        controls = tagList(
          pbtn_group("b2-dist-lev", list(
            c("ISCED11_35", "Upper secondary"),
            c("ISCED11_45", "Post-secondary non-tertiary"),
            c("ISCED11_55", "Short-cycle tertiary")
          ), "ISCED11_35"),
          pbtn_group("b2-dist-sex", list(
            c("_T", "Total"), c("F", "Women"), c("M", "Men")
          ), "_T")
        )),
      panel("ch_b2_share", "School-based vs combined school/work-based VET by country",
        kicker = "VET Programme Type",
        note = "% of upper-secondary VET students — combined school-and-work-based vs school-based only",
        source = paste0(SRC, " — vet_share"), height = 1000),
      panel("ch_b2_rptr", "Share of students who repeat a grade — Women vs Men",
        kicker = "Grade Repetition",
        note = "Percentage of students who are repeaters within the same education level, by gender",
        source = paste0(SRC, " — repeaters"), height = 1000,
        controls = pbtn_group("b2-rptr-lev", list(
          c("ISCED11_1",  "Primary"),
          c("ISCED11_24", "Lower secondary"),
          c("ISCED11_34", "Upper secondary general")
        ), "ISCED11_1"))
    )
  }

  # True VET share WITHIN a level, derived from enrolment counts: ENRL(vocational
  # level) / ENRL(parent level). (The vet_dist flow is a distribution of VET students
  # ACROSS levels — not a within-level share — so it cannot answer this question.)
  VET_PAIRS <- list(ISCED11_35 = "ISCED11_3", ISCED11_45 = "ISCED11_4",
                    ISCED11_55 = "ISCED11_5")

  server <- function(input, output, session, rv) {

    output$ch_b2_dist <- renderChart({
      lev <- input[["b2-dist-lev"]] %||% "ISCED11_35"
      sex <- input[["b2-dist-sex"]] %||% "_T"
      tot_lev <- VET_PAIRS[[lev]]
      rows <- fetch_data("enrol_counts",
        list(EDUCATION_LEV = c(lev, tot_lev), MEASURE = "ENRL", MOBILITY = "_T", SEX = sex),
        start = "2015")
      mv <- latest_by_area(rows[rows$EDUCATION_LEV == lev, , drop = FALSE])
      mt <- latest_by_area(rows[rows$EDUCATION_LEV == tot_lev, , drop = FALSE])
      codes <- intersect(mv$code, mt$code)
      same_yr <- lba_years(mv, codes) == lba_years(mt, codes)   # ratio only within one year
      value <- ifelse(same_yr, lba_pick(mv, codes) / lba_pick(mt, codes) * 100, NA_real_)
      items <- data.frame(code = codes, value = value, year = lba_years(mv, codes),
                          stringsAsFactors = FALSE)
      items <- items[!is.na(items$value), , drop = FALSE]
      if (!nrow(items)) stop("No enrolment counts available for this level.")
      barH(items, list(unit = "%", max = 100, decimals = 1), country = rv$country, country2 = rv$country2)
    })

    # vet_share unit is "% within sub-group" (share that is school+work-based); the
    # school-only share is the complement. Stacked so the two sum to 100%.
    output$ch_b2_share <- renderChart({
      rSw <- fetch_data("vet_share", list(EDUCATION_LEV = "ISCED11_35SW", SEX = "_T"), start = "2015")
      mSw <- latest_by_area(rSw)
      sorted <- sort_items(data.frame(code = mSw$code, value = mSw$value, stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      codes  <- sorted$code
      sw_vals <- lba_pick(mSw, codes)
      school_vals <- ifelse(is.na(sw_vals), NA_real_, pmax(0, 100 - sw_vals))
      stackedH(labels, list(
        list(label = "School+work-based VET", data = sw_vals,     color = PALETTE[2], years = lba_years(mSw, codes)),
        list(label = "School-based VET",      data = school_vals, color = PALETTE[1])
      ), list(unit = "%", max = 100), country = rv$country, country2 = rv$country2)
    })

    # repeaters: SEX has only F/M (no total) — grouped bars, sorted by women's share.
    output$ch_b2_rptr <- renderChart({
      lev <- input[["b2-rptr-lev"]] %||% "ISCED11_1"
      rF <- fetch_data("repeaters", list(EDUCATION_LEV = lev, SEX = "F"), start = "2015")
      rM <- fetch_data("repeaters", list(EDUCATION_LEV = lev, SEX = "M"), start = "2015")
      mF <- latest_by_area(rF); mM <- latest_by_area(rM)
      allCodes <- unique(c(mF$code, mM$code))
      sorted <- sort_items(data.frame(code = allCodes, value = lba_pick(mF, allCodes), stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      codes  <- sorted$code
      groupedH(labels, list(
        list(label = "Women", data = lba_pick(mF, codes), color = PALETTE[3], years = lba_years(mF, codes)),
        list(label = "Men",   data = lba_pick(mM, codes), color = PALETTE[1], years = lba_years(mM, codes))
      ), list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["B2"]] <<- list(
    title = "Upper Secondary & VET",
    subtitle = paste("How is vocational education organised across countries?",
      "See how each country's VET students are distributed across education levels,",
      "how upper-secondary VET splits between school-based and combined",
      "school-and-work-based programmes, and which countries repeat students the most."),
    ui = ui, server = server
  )
})

# ── B3: Tertiary Entry & Profile ──────────────────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_b3_entry", "First-time tertiary entrants by level of entry",
          kicker = "First-Time Entrants",
          note = "% of first-time tertiary entrants who start at the selected level (a country's levels sum to 100)",
          source = paste0(SRC, " — first_time_tert"), height = 1000,
          controls = pbtn_group("b3-entry-lev", list(
            c("ISCED11_6", "Bachelor's level"),
            c("ISCED11_5", "Short-cycle tertiary"),
            c("ISCED11_7", "Master's level")
          ), "ISCED11_6")),
        panel("ch_b3_ptft", "Share of part-time students at tertiary level",
          kicker = "Part-time Study",
          note = "Part-time students as a share of all enrolled tertiary students (%)",
          source = paste0(SRC, " — ptft_share"), height = 1000,
          controls = pbtn_group("b3-ptft-lev", list(
            c("ISCED11_6", "Bachelor's level"),
            c("ISCED11_7", "Master's level"),
            c("ISCED11_8", "Doctoral level")
          ), "ISCED11_6"))
      ),
      panel("ch_b3_inst", "Public vs private institution enrolment at tertiary level",
        kicker = "Institution Type",
        note = "Share of tertiary students enrolled in public and private institutions (%)",
        source = paste0(SRC, " — inst_share"), height = 1000,
        controls = pbtn_group("b3-inst-lev", list(
          c("ISCED11_6", "Bachelor's level"),
          c("ISCED11_7", "Master's level"),
          c("ISCED11_8", "Doctoral level")
        ), "ISCED11_6")),
      panel("ch_b3_meanage", "Mean age of new tertiary entrants by country",
        kicker = "Age at Entry",
        note = "Average age (in years) of first-time new entrants at tertiary level",
        source = paste0(SRC, " — mean_age"), height = 1000,
        controls = pbtn_group("b3-meanage-lev", list(
          c("ISCED11_6", "Bachelor's level"),
          c("ISCED11_5", "Short-cycle tertiary"),
          c("ISCED11_7", "Master's level"),
          c("ISCED11_8", "Doctoral level")
        ), "ISCED11_6"))
    )
  }

  server <- function(input, output, session, rv) {

    # first_time_tert: EDUCATION_LEV toggled; MEASURE pinned NENT.
    output$ch_b3_entry <- renderChart({
      lev <- input[["b3-entry-lev"]] %||% "ISCED11_6"
      rows <- fetch_data("first_time_tert",
        list(EDUCATION_LEV = lev, MEASURE = "NENT", MOBILITY = "_T", SEX = "_T"), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    # ptft_share: EDUCATION_LEV toggled; INTENSITY pinned PT (part-time share).
    output$ch_b3_ptft <- renderChart({
      lev <- input[["b3-ptft-lev"]] %||% "ISCED11_6"
      rows <- fetch_data("ptft_share",
        list(EDUCATION_LEV = lev, INTENSITY = "PT", SEX = "_T"), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "%", max = 100, decimals = 1), country = rv$country, country2 = rv$country2)
    })

    # inst_share: public vs private, stacked.
    output$ch_b3_inst <- renderChart({
      lev <- input[["b3-inst-lev"]] %||% "ISCED11_6"
      rPub  <- fetch_data("inst_share",
        list(EDUCATION_LEV = lev, MEASURE = "ENRL", INST_TYPE_EDU = "INST_EDU_PUB", SEX = "_T"), start = "2015")
      rPriv <- fetch_data("inst_share",
        list(EDUCATION_LEV = lev, MEASURE = "ENRL", INST_TYPE_EDU = "INST_EDU_PRIV", SEX = "_T"), start = "2015")
      mPub <- latest_by_area(rPub); mPriv <- latest_by_area(rPriv)
      allCodes <- unique(c(mPub$code, mPriv$code))
      sorted <- sort_items(data.frame(code = allCodes, value = lba_pick(mPub, allCodes), stringsAsFactors = FALSE))
      labels <- vapply(sorted$code, area_label, character(1))
      codes  <- sorted$code
      stackedH(labels, list(
        list(label = "Public institutions",  data = lba_pick(mPub, codes),  color = PALETTE[1], years = lba_years(mPub, codes)),
        list(label = "Private institutions", data = lba_pick(mPriv, codes), color = PALETTE[3], years = lba_years(mPriv, codes))
      ), list(unit = "%", max = 100), country = rv$country, country2 = rv$country2)
    })

    # mean_age: EDUCATION_LEV toggled; MEASURE pinned NENT.
    output$ch_b3_meanage <- renderChart({
      lev <- input[["b3-meanage-lev"]] %||% "ISCED11_6"
      rows <- fetch_data("mean_age",
        list(EDUCATION_LEV = lev, MEASURE = "NENT", MOBILITY = "_T", SEX = "_T"), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = " yrs", decimals = 1), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["B3"]] <<- list(
    title = "Tertiary Entry & Profile",
    subtitle = paste("Where do students enter tertiary education, and what does the",
      "student body look like? Explore the level at which first-time entrants start,",
      "part-time participation, the public/private balance of institutions,",
      "and the age at which students typically begin."),
    ui = ui, server = server
  )
})

# ── B4: Fields of Study ────────────────────────────────────────────
local({

  # Latest row per EDUCATION_FIELD for one REF_AREA, dropping the all-total /
  # STEM-aggregate / generic codes so the remaining fields form a clean distribution.
  latest_by_field <- function(rows, area) {
    empty <- data.frame(field = character(0), value = numeric(0), year = character(0),
                        label = character(0), stringsAsFactors = FALSE)
    if (!nrow(rows) || is.null(area)) return(empty)
    sub <- rows[rows$REF_AREA == area, , drop = FALSE]
    if (!nrow(sub)) return(empty)
    sub$.val <- val_col(sub)
    sub <- sub[!is.na(sub$.val) & !is.na(sub$EDUCATION_FIELD) & nzchar(sub$EDUCATION_FIELD) &
               !(sub$EDUCATION_FIELD %in% c("_TX_U", "F05T07", "F00")), , drop = FALSE]
    if (!nrow(sub)) return(empty)
    sub <- sub[order(sub$EDUCATION_FIELD, sub$TIME_PERIOD), , drop = FALSE]
    out <- sub[!duplicated(sub$EDUCATION_FIELD, fromLast = TRUE), , drop = FALSE]
    lbl <- if ("EDUCATION_FIELD_LABEL" %in% names(out)) out$EDUCATION_FIELD_LABEL else out$EDUCATION_FIELD
    data.frame(field = out$EDUCATION_FIELD, value = out$.val, year = out$TIME_PERIOD,
               label = lbl, stringsAsFactors = FALSE)
  }

  field_val <- function(df, fld) { i <- match(fld, df$field); if (is.na(i)) NA_real_ else df$value[i] }

  ui <- function() {
    tagList(
      panel("ch_b4_field", "Tertiary students by field of study — highlight country vs OECD",
        kicker = "Field Distribution",
        note = "Share of enrolled students, new entrants or graduates in each broad field, all tertiary levels (%)",
        source = paste0(SRC, " — grad_field"), height = 500,
        controls = pbtn_group("b4-field-measure", list(
          c("ENRL", "Enrolled"), c("NENT", "New entrants"), c("GRAD", "Graduates")
        ), "ENRL")),
      panel("ch_b4_gender", "Share of women among new tertiary entrants by field",
        kicker = "Gender & Field",
        note = paste("Female share of new entrants (%) — by tertiary level for the highlight country,",
                     "or bachelor's level across countries"),
        source = paste0(SRC, " — gender_share"), height = 1000,
        controls = pbtn_group("b4-gender-view", list(
          c("country", "Highlight country"), c("oecd", "All countries")
        ), "country"))
    )
  }

  server <- function(input, output, session, rv) {

    # grad_field carries a real SEX total, so the raw distribution can be read directly
    # (no averaging of female/male shares, which only equals the true total when the
    # sexes are equal in size).
    output$ch_b4_field <- renderChart({
      measure <- input[["b4-field-measure"]] %||% "ENRL"
      co <- rv$country; cc <- rv$country2
      cmp_code <- if (!is.null(cc) && cc != co) cc else NULL
      rows <- fetch_data("grad_field",
        list(EDUCATION_LEV = "ISCED11_5T8", MEASURE = measure, MOBILITY = "_T", SEX = "_T"),
        start = "2015")

      fCty  <- latest_by_field(rows, co)
      fOecd <- latest_by_field(rows, "OECD")
      fCmp  <- if (!is.null(cmp_code)) latest_by_field(rows, cmp_code) else
                 data.frame(field = character(0), value = numeric(0), year = character(0),
                           label = character(0), stringsAsFactors = FALSE)

      all_fields <- unique(c(fCty$field, fOecd$field))
      if (!length(all_fields)) stop(paste("No field-of-study data for", area_label(co)))

      field_label <- function(fld) {
        i <- match(fld, fCty$field); if (!is.na(i)) return(fCty$label[i])
        i <- match(fld, fOecd$field); if (!is.na(i)) return(fOecd$label[i])
        fld
      }
      order_key <- vapply(all_fields, function(f) { v <- field_val(fCty, f); if (is.na(v)) 0 else v }, numeric(1))
      ordered_fields <- all_fields[order(-order_key)]

      labels      <- vapply(ordered_fields, field_label, character(1))
      countryData <- vapply(ordered_fields, function(f) field_val(fCty, f),  numeric(1))
      oecdData    <- vapply(ordered_fields, function(f) field_val(fOecd, f), numeric(1))
      cmpData     <- vapply(ordered_fields, function(f) field_val(fCmp, f),  numeric(1))
      hasOecd <- any(!is.na(oecdData))
      hasCmp  <- !is.null(cmp_code) && any(!is.na(cmpData))

      series <- list(list(label = area_label(co), data = countryData, color = HL_COLOR))
      if (hasCmp)  series <- c(series, list(list(label = area_label(cc), data = cmpData, color = CMP_COLOR)))
      if (hasOecd) series <- c(series, list(list(label = "OECD average", data = oecdData, color = "#003865")))

      groupedH(labels, series, list(unit = "%", decimals = 1))
    })

    # gender_share: female share of new entrants, either by level (highlight country)
    # or by country (bachelor's level, the broadest single level with full coverage).
    output$ch_b4_gender <- renderChart({
      view <- input[["b4-gender-view"]] %||% "country"
      levels      <- c("ISCED11_5", "ISCED11_6", "ISCED11_7", "ISCED11_8")
      levelLabels <- c("Short-cycle tertiary", "Bachelor's", "Master's", "Doctoral")

      maps <- lapply(levels, function(lev) {
        rows <- fetch_data("gender_share",
          list(EDUCATION_LEV = lev, MEASURE = "NENT", MOBILITY = "_T", SEX = "F"), start = "2015")
        latest_by_area(rows)
      })

      if (view == "country") {
        vals <- vapply(maps, function(m) lba_value(m, rv$country), numeric(1))
        keep <- !is.na(vals)
        if (!any(keep)) stop(paste("No data for", area_label(rv$country)))
        items <- data.frame(code = levels[keep], label = levelLabels[keep], value = vals[keep],
                            stringsAsFactors = FALSE)
        barH(items, list(unit = "%", max = 100, decimals = 1), country = rv$country, country2 = rv$country2)
      } else {
        rowsTot <- fetch_data("gender_share",
          list(EDUCATION_LEV = "ISCED11_6", MEASURE = "NENT", MOBILITY = "_T", SEX = "F"), start = "2015")
        mTot <- latest_by_area(rowsTot)
        items <- data.frame(code = mTot$code, value = mTot$value, year = mTot$year, stringsAsFactors = FALSE)
        barH(items, list(unit = "%", max = 100, decimals = 1), country = rv$country, country2 = rv$country2)
      }
    })
  }

  PAGES[["B4"]] <<- list(
    title = "What Students Study",
    subtitle = paste("What do students study at tertiary level, and how does gender shape those choices?",
      "See the distribution of enrolled students, new entrants and graduates by broad field,",
      "and compare the share of women entering each field across countries."),
    ui = ui, server = server
  )
})

# ── B5: International Student Mobility ─────────────────────────────
local({

  # Top-10 rows by a dimension (ORIGIN/DESTINATION), keeping ISO-3 country codes only
  # (the dim also carries continent/world aggregates that would otherwise dominate).
  # `keep` optionally restricts the dim codes further (e.g. to comparably-covered areas).
  top10_by_dim <- function(rows, dim_col, keep = NULL) {
    empty <- data.frame(code = character(0), label = character(0), value = numeric(0),
                        year = character(0), stringsAsFactors = FALSE)
    if (!nrow(rows) || is.null(rows[[dim_col]])) return(empty)
    rows$.val <- val_col(rows)
    rows$.dim <- rows[[dim_col]]
    sub <- rows[!is.na(rows$.dim) & grepl("^[A-Z]{3}$", rows$.dim) & !is.na(rows$.val), , drop = FALSE]
    if (!is.null(keep)) sub <- sub[sub$.dim %in% keep, , drop = FALSE]
    if (!nrow(sub)) return(empty)
    sub <- sub[order(sub$.dim, sub$TIME_PERIOD), , drop = FALSE]
    out <- sub[!duplicated(sub$.dim, fromLast = TRUE), , drop = FALSE]
    lbl_col <- paste0(dim_col, "_LABEL")
    labels <- if (lbl_col %in% names(out)) out[[lbl_col]] else out$.dim
    labels <- ifelse(is.na(labels) | !nzchar(labels), out$.dim, labels)
    df <- data.frame(code = out$.dim, label = labels, value = out$.val,
                     year = out$TIME_PERIOD, stringsAsFactors = FALSE)
    df <- df[!is.na(df$value) & df$value > 0, , drop = FALSE]
    df <- df[order(-df$value), , drop = FALSE]
    df[seq_len(min(10, nrow(df))), , drop = FALSE]
  }

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_b5_inbound", "Mobile students as a share of enrolment by country",
          kicker = "Inbound Mobility",
          note = "International/mobile students as % of all students enrolled at that level",
          source = paste0(SRC, " — mobile_share"), height = 1000,
          controls = pbtn_group("b5-inbound-lev", list(
            c("ISCED11_6", "Bachelor's"),
            c("ISCED11_7", "Master's"),
            c("ISCED11_8", "Doctoral"),
            c("ISCED11_5", "Short-cycle")
          ), "ISCED11_6")),
        panel("ch_b5_abroad", "National students enrolled abroad by country",
          kicker = "Outbound Mobility",
          note = "Students enrolled abroad as % of total national tertiary students",
          source = paste0(SRC, " — students_abroad"), height = 1000)
      ),
      panel("ch_b5_origin", "Where mobile students in the highlight country come from",
        kicker = "Origin of Mobile Students",
        note = "Top 10 countries of origin of mobile students enrolled at tertiary level (%)",
        source = paste0(SRC, " — mobile_origin"), height = 500),
      panel("ch_b5_dest", "Where students from the highlight country study abroad",
        kicker = "Where Students Go Abroad",
        note = paste("Top 10 destination countries — % of the highlight country's tertiary",
                     "students abroad (among destinations reporting to the OECD)"),
        source = paste0(SRC, " — derived from mobile_origin + enrolment counts"), height = 500)
    )
  }

  server <- function(input, output, session, rv) {

    # mobile_share: the ISCED11_5T7 tertiary aggregate has no data — only single levels do.
    output$ch_b5_inbound <- renderChart({
      lev <- input[["b5-inbound-lev"]] %||% "ISCED11_6"
      rows <- fetch_data("mobile_share", list(EDUCATION_LEV = lev, MEASURE = "ENRL", SEX = "_T"), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    # students_abroad: all dims pinned in the catalog — no filters needed beyond the flow key.
    output$ch_b5_abroad <- renderChart({
      rows <- fetch_data("students_abroad", list(), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    # mobile_origin: REF_AREA = destination (highlight country); ORIGIN = source country;
    # value = % of the highlight country's international students from each origin.
    # Fetch all destinations (country-independent for the snapshot); filter in R.
    # Excludes ORIGIN == highlight country (homecoming nationals, not inbound students).
    output$ch_b5_origin <- renderChart({
      rows <- fetch_data("mobile_origin", list(), start = "2015")
      rows <- rows[rows$REF_AREA == rv$country & rows$ORIGIN != rv$country, , drop = FALSE]
      items <- top10_by_dim(rows, "ORIGIN")
      if (!nrow(items)) stop(paste("No origin data available for", area_label(rv$country)))
      barH(items, list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    # True destination distribution, DERIVED (no direct outbound-by-destination flow
    # exists in the OECD education database): each reporting host's international-student
    # count (enrol_counts, MOBILITY=MOB, tertiary leaf levels summed — the 5T8 aggregate
    # is not reported for counts) x the share of them coming from the highlight country
    # (mobile_origin) = that host's students from the country; normalised across hosts.
    # Verified for DEU: AUT 29%, NLD 19%, CHE 9% — matches published figures.
    TERT_LEAF <- c("ISCED11_5", "ISCED11_6", "ISCED11_7", "ISCED11_8")
    output$ch_b5_dest <- renderChart({
      co <- rv$country
      sh <- fetch_data("mobile_origin", list(), start = "2015")
      sh <- sh[sh$ORIGIN == co & sh$REF_AREA != co & grepl("^[A-Z]{3}$", sh$REF_AREA), , drop = FALSE]
      msh <- latest_by_area(sh)
      ct <- fetch_data("enrol_counts",
        list(EDUCATION_LEV = TERT_LEAF, MEASURE = "ENRL", MOBILITY = "MOB", SEX = "_T"),
        start = "2015")
      ct$.v <- val_col(ct)
      ct <- ct[!is.na(ct$.v), , drop = FALSE]
      agg <- stats::aggregate(.v ~ REF_AREA + TIME_PERIOD, ct, sum)
      names(agg) <- c("REF_AREA", "TIME_PERIOD", "OBS_VALUE")
      mct <- latest_by_area(agg)
      hosts <- intersect(msh$code, mct$code)
      cnt <- lba_pick(msh, hosts) / 100 * lba_pick(mct, hosts)
      tot <- sum(cnt, na.rm = TRUE)
      if (!length(hosts) || !is.finite(tot) || tot <= 0)
        stop(paste("No destination data available for", area_label(co)))
      items <- data.frame(code = hosts, value = cnt / tot * 100,
                          year = lba_years(msh, hosts), stringsAsFactors = FALSE)
      items <- items[!is.na(items$value) & items$value > 0, , drop = FALSE]
      items <- items[order(-items$value), , drop = FALSE]
      items <- items[seq_len(min(10, nrow(items))), , drop = FALSE]
      barH(items, list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["B5"]] <<- list(
    title = "International Student Mobility",
    subtitle = paste("How mobile are tertiary students across borders?",
      "See which countries attract the most international students,",
      "how many national students study abroad, where mobile students in",
      "the highlight country come from, and where students from the highlight country go."),
    ui = ui, server = server
  )
})
