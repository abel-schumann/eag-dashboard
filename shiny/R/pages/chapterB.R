# Chapter B — Access to education, participation and progression.
# B1–B5 follow the same contract as R/pages/chapterA.R (page A1, the reference).

TERTIARY_LEVELS <- list(c("ISCED11_5T8", "All tertiary"), c("ISCED11_5", "Short-cycle tertiary"),
  c("ISCED11_6", "Bachelor's"), c("ISCED11_7", "Master's"), c("ISCED11_8", "Doctoral"))

# ── B1: Enrolment across the life course ─────────────────────────
local({
  FSRC <- paste0(SRC, " — enrolment rates")
  AGES <- 3:29

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_b1_rate", "Enrolment rates by age group",
          kicker = "Enrolment",
          note = "Students enrolled in formal education as a share of the population of the same age group (%)",
          source = FSRC, height = 1000,
          controls = pbtn_group("b1-age", list(
            c("Y3T5",   "3-5 year-olds"),
            c("Y6T14",  "6-14 year-olds"),
            c("Y15T19", "15-19 year-olds"),
            c("Y20T24", "20-24 year-olds"),
            c("Y25T29", "25-29 year-olds")
          ), "Y15T19")),
        panel("ch_b1_rptr", "Repeaters in general education",
          kicker = "Grade repetition",
          note = "Repeaters as a share of all students enrolled at the selected level (%)",
          source = paste0(SRC, " — repetition rates"), height = 1000,
          controls = tagList(
            pbtn_group("b1-rptr-lev", list(
              c("ISCED11_1",  "Primary"),
              c("ISCED11_24", "Lower secondary"),
              c("ISCED11_34", "Upper secondary")
            ), "ISCED11_1"),
            pbtn_group("b1-rptr-sex", list(c("_T", "Total"), c("F", "Girls"), c("M", "Boys")), "_T")))
      ),
      panel("ch_b1_ages", "Enrolment rates from early childhood to adulthood",
        kicker = "Enrolment by age",
        note = tagList("Students enrolled in formal education as a share of the population at each age from 3 to 29 (%): ",
                       countries_and_oecd()),
        source = FSRC, height = 420)
    )
  }

  server <- function(input, output, session, rv) {

    # enrol_rate publishes registered ECEC services outside ISCED beside formal
    # education (EDUCATION_TYPE), so the type is always pinned to FE.
    output$ch_b1_rate <- renderChart({
      age <- input[["b1-age"]] %||% "Y15T19"
      rows <- fetch_data("enrol_rate", list(EDUCATION_LEV = "_T", EDUCATION_TYPE = "FE", SEX = "_T", AGE = age), start = "2015")
      barH(latest_by_area(rows), list(unit = "%", max = 100, decimals = 1), country = rv$country, country2 = rv$country2)
    })

    output$ch_b1_rptr <- renderChart({
      lev <- input[["b1-rptr-lev"]] %||% "ISCED11_1"
      sex <- input[["b1-rptr-sex"]] %||% "_T"
      rows <- fetch_data("repetition", list(EDUCATION_LEV = lev, SEX = sex), start = "2015")
      barH(latest_by_area(rows), list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    # Single-year ages, one reference year per area (no mixing of years along the curve).
    output$ch_b1_ages <- renderChart({
      co <- rv$country; cc <- rv$country2
      rows <- fetch_data("enrol_rate", list(EDUCATION_LEV = "_T", EDUCATION_TYPE = "FE", SEX = "_T",
                                            AGE = paste0("Y", AGES)), start = "2015")
      rows <- latest_area_rows(rows)
      keys <- paste0("Y", AGES)
      latest <- stats::setNames(lapply(keys, function(a) latest_by_area(rows[rows$AGE == a, , drop = FALSE])), keys)
      series <- country_series(keys, latest, co, cc, avg_first = FALSE)
      series <- Filter(function(s) any(is.finite(s$data)), series)
      if (!length(series)) stop("No data for this selection")
      e <- lineChart(as.character(AGES), series, list(unit = "%", min = 0))
      e$x$opts$xAxis[[1]]$name <- "Age"
      e$x$opts$xAxis[[1]]$nameLocation <- "middle"
      e$x$opts$xAxis[[1]]$nameGap <- 26
      e$x$opts$yAxis[[1]]$max <- 100
      # Straight segments: smoothing can draw rates above 100 % between ages.
      for (i in seq_along(e$x$opts$series)) e$x$opts$series[[i]]$smooth <- FALSE
      e
    })
  }

  PAGES[["B1"]] <<- list(
    title = "Enrolment across the life course",
    subtitle = paste("Who is in education, and at what age? Compare enrolment rates from early childhood",
      "to early adulthood, follow how participation changes with each year of age,",
      "and see how many students repeat a grade in primary and secondary education."),
    ui = ui, server = server
  )
})

# ── B2: Upper secondary education and VET ────────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_b2_orient", "Enrolment in general and vocational upper secondary programmes",
          kicker = "Programme orientation",
          note = "Share of 15-19 year-olds enrolled in upper secondary general and in upper secondary vocational programmes (%)",
          source = paste0(SRC, " — enrolment rates"), height = 1000,
          controls = pbtn_group("b2-orient-sex", list(c("_T", "Total"), c("F", "Women"), c("M", "Men")), "_T")),
        panel("ch_b2_share", "Vocational students in combined school- and work-based programmes",
          kicker = "Work-based learning",
          note = "Share of vocational students at the selected level enrolled in combined school- and work-based programmes (%)",
          source = paste0(SRC, " — school- and work-based programmes"), height = 1000,
          controls = pbtn_group("b2-share-lev", list(
            c("ISCED11_35SW", "Upper secondary"),
            c("ISCED11_45SW", "Post-secondary non-tertiary"),
            c("ISCED11_55SW", "Short-cycle tertiary")
          ), "ISCED11_35SW"))
      )
    )
  }

  server <- function(input, output, session, rv) {

    # Published enrolment rates by programme orientation (same reference year for both).
    output$ch_b2_orient <- renderChart({
      sex <- input[["b2-orient-sex"]] %||% "_T"
      r_voc <- fetch_data("enrol_rate", list(EDUCATION_LEV = "ISCED11_35", EDUCATION_TYPE = "FE",
                                             SEX = sex, AGE = "Y15T19"), start = "2015")
      r_gen <- fetch_data("enrol_rate", list(EDUCATION_LEV = "ISCED11_34", EDUCATION_TYPE = "FE",
                                             SEX = sex, AGE = "Y15T19"), start = "2015")
      parts <- common_latest(list(r_voc, r_gen), total = NULL)
      m_voc <- parts[[1]]; m_gen <- parts[[2]]
      sorted <- sort_items(m_voc[, c("code", "value")])
      stackedH(vapply(sorted$code, area_label, character(1)), list(
        list(label = "Vocational", data = lba_pick(m_voc, sorted$code), color = PALETTE[2], years = lba_years(m_voc, sorted$code)),
        list(label = "General",    data = lba_pick(m_gen, sorted$code), color = PALETTE[4], years = lba_years(m_gen, sorted$code))
      ), list(unit = "%", max = 100), country = rv$country, country2 = rv$country2)
    })

    output$ch_b2_share <- renderChart({
      lev <- input[["b2-share-lev"]] %||% "ISCED11_35SW"
      rows <- fetch_data("vet_share", list(EDUCATION_LEV = lev, SEX = "_T"), start = "2015")
      barH(latest_by_area(rows), list(unit = "%", max = 100, decimals = 1),
        country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["B2"]] <<- list(
    title = "Upper secondary education and VET",
    subtitle = paste("How important is vocational education and training (VET)?",
      "Compare how many 15-19 year-olds are enrolled in vocational and in general upper secondary programmes,",
      "and how many vocational students combine learning at school with learning at the workplace."),
    ui = ui, server = server
  )
})

# ── B3: Entry to tertiary education ──────────────────────────────
local({

  ui <- function() {
    tagList(
      div(class = "panel-grid",
        panel("ch_b3_entry", "First-time entrants to tertiary education by level",
          kicker = "First-time entrants",
          note = "Share of first-time entrants to tertiary education who enter at the selected level (%)",
          source = paste0(SRC, " — first-time entrants"), height = 1000,
          controls = pbtn_group("b3-entry-lev", list(
            c("ISCED11_5", "Short-cycle tertiary"),
            c("ISCED11_6", "Bachelor's"),
            c("ISCED11_7", "Master's")
          ), "ISCED11_6")),
        panel("ch_b3_ptft", "Part-time students in tertiary education",
          kicker = "Part-time study",
          note = "Share of students at the selected level who are enrolled part time (%)",
          source = paste0(SRC, " — part-time and full-time students"), height = 1000,
          controls = pbtn_group("b3-ptft-lev", list(
            c("ISCED11_6", "Bachelor's"),
            c("ISCED11_7", "Master's"),
            c("ISCED11_8", "Doctoral")
          ), "ISCED11_6"))
      ),
      div(class = "panel-grid",
        panel("ch_b3_inst", "Students in public and private institutions",
          kicker = "Type of institution",
          note = "Distribution of students at the selected level of tertiary education by type of institution (%)",
          source = paste0(SRC, " — type of institution"), height = 1000,
          controls = pbtn_group("b3-inst-lev", list(
            c("ISCED11_6", "Bachelor's"),
            c("ISCED11_7", "Master's"),
            c("ISCED11_8", "Doctoral")
          ), "ISCED11_6")),
        panel("ch_b3_meanage", "Mean age of new entrants",
          kicker = "Age at entry",
          note = "Average age of students entering the selected level of tertiary education (years)",
          source = paste0(SRC, " — mean age"), height = 1000,
          controls = pbtn_group("b3-meanage-lev", list(
            c("ISCED11_5", "Short-cycle tertiary"),
            c("ISCED11_6", "Bachelor's"),
            c("ISCED11_7", "Master's"),
            c("ISCED11_8", "Doctoral")
          ), "ISCED11_6"))
      )
    )
  }

  server <- function(input, output, session, rv) {

    output$ch_b3_entry <- renderChart({
      lev <- input[["b3-entry-lev"]] %||% "ISCED11_6"
      rows <- fetch_data("first_time_tert",
        list(EDUCATION_LEV = lev, MEASURE = "NENT", MOBILITY = "_T", SEX = "_T"), start = "2015")
      barH(latest_by_area(rows), list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    output$ch_b3_ptft <- renderChart({
      lev <- input[["b3-ptft-lev"]] %||% "ISCED11_6"
      rows <- fetch_data("ptft_share",
        list(EDUCATION_LEV = lev, INTENSITY = "PT", SEX = "_T"), start = "2015")
      barH(latest_by_area(rows), list(unit = "%", max = 100, decimals = 1), country = rv$country, country2 = rv$country2)
    })

    output$ch_b3_inst <- renderChart({
      lev <- input[["b3-inst-lev"]] %||% "ISCED11_6"
      rPub  <- fetch_data("inst_share",
        list(EDUCATION_LEV = lev, MEASURE = "ENRL", INST_TYPE_EDU = "INST_EDU_PUB", SEX = "_T"), start = "2015")
      rPriv <- fetch_data("inst_share",
        list(EDUCATION_LEV = lev, MEASURE = "ENRL", INST_TYPE_EDU = "INST_EDU_PRIV", SEX = "_T"), start = "2015")
      parts <- common_latest(list(rPub, rPriv))
      mPub <- parts[[1]]; mPriv <- parts[[2]]
      allCodes <- unique(c(mPub$code, mPriv$code))
      sorted <- sort_items(data.frame(code = allCodes, value = lba_pick(mPub, allCodes), stringsAsFactors = FALSE))
      codes  <- sorted$code
      stackedH(vapply(codes, area_label, character(1)), list(
        list(label = "Public institutions",  data = lba_pick(mPub, codes),  color = PALETTE[1], years = lba_years(mPub, codes)),
        list(label = "Private institutions", data = lba_pick(mPriv, codes), color = PALETTE[3], years = lba_years(mPriv, codes))
      ), list(unit = "%", max = 100), country = rv$country, country2 = rv$country2)
    })

    output$ch_b3_meanage <- renderChart({
      lev <- input[["b3-meanage-lev"]] %||% "ISCED11_6"
      rows <- fetch_data("mean_age",
        list(EDUCATION_LEV = lev, MEASURE = "NENT", MOBILITY = "_T", SEX = "_T"), start = "2015")
      barH(latest_by_area(rows), list(unit = "years", decimals = 1), country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["B3"]] <<- list(
    title = "Entry to tertiary education",
    subtitle = paste("At which level do students enter tertiary education, and who are they?",
      "Compare where first-time entrants start, how many students study part time,",
      "the balance between public and private institutions, and the age at which students enter."),
    ui = ui, server = server
  )
})

# ── B4: Fields of study ──────────────────────────────────────────
local({
  field_choices <- lapply(names(BROAD_FIELDS), function(code) c(code, BROAD_FIELDS[[code]]))

  ui <- function() tagList(
    panel("ch_b4_dist", "Distribution of tertiary students by field of study",
      kicker = "Fields of study",
      note = tagList("Share of students, new entrants or graduates at the selected level in each broad field (%): ",
                     countries_and_oecd()),
      source = paste0(SRC, " — distribution by field of study"), height = 560,
      controls = tagList(
        pbtn_group("b4-dist-measure", list(c("ENRL", "Enrolled students"),
          c("NENT", "New entrants"), c("GRAD", "Graduates")), "GRAD"),
        pbtn_group("b4-dist-lev", TERTIARY_LEVELS, "ISCED11_5T8"))),
    panel("ch_b4_women", "Share of women in a field of study",
      kicker = "Gender",
      note = "Women as a share of all new entrants or graduates in the selected field and level of tertiary education (%)",
      source = paste0(SRC, " — share of women by field of study"), height = 1000,
      controls = tagList(
        pbtn_group("b4-field", field_choices, "F07"),
        pbtn_group("b4-women-measure", list(c("NENT", "New entrants"), c("GRAD", "Graduates")), "NENT"),
        pbtn_group("b4-women-lev", TERTIARY_LEVELS, "ISCED11_5T8")))
  )

  server <- function(input, output, session, rv) {
    # Published field shares; categories are the ten broad fields (generic programmes
    # and the STEM aggregate are left out). Bars are ordered by the OECD average.
    output$ch_b4_dist <- renderChart({
      lev <- input[["b4-dist-lev"]] %||% "ISCED11_5T8"
      measure <- input[["b4-dist-measure"]] %||% "GRAD"
      rows <- fetch_data("grad_field", list(EDUCATION_LEV = lev, EDUCATION_FIELD = names(BROAD_FIELDS),
        MEASURE = measure, MOBILITY = "_T", SEX = "_T"), start = "2015")
      rows <- best_area_rows(rows, "EDUCATION_FIELD")
      keys <- names(BROAD_FIELDS)
      latest <- stats::setNames(lapply(keys, function(f)
        latest_by_area(rows[rows$EDUCATION_FIELD == f, , drop = FALSE])), keys)
      series <- country_series(keys, latest, rv$country, rv$country2, avg_first = FALSE)
      o <- order_categories(series, rv$country)
      series <- lapply(series, function(s) { s$data <- s$data[o]; s$years <- s$years[o]; s })
      note <- oecd_coverage_note(series)
      series <- Filter(function(s) any(is.finite(s$data)), series)
      if (!length(series)) stop("No data for this selection")
      groupedH(unname(BROAD_FIELDS[keys[o]]), series, list(unit = "%", decimals = 1, label_width = 320, note = note),
               country = rv$country, country2 = rv$country2)
    })
    output$ch_b4_women <- renderChart({
      field <- input[["b4-field"]] %||% "F07"
      lev <- input[["b4-women-lev"]] %||% "ISCED11_5T8"
      measure <- input[["b4-women-measure"]] %||% "NENT"
      rows <- fetch_data("field_share", list(EDUCATION_LEV = lev, EDUCATION_FIELD = field,
        MEASURE = measure, MOBILITY = "_T", SEX = "F"), start = "2015")
      barH(latest_by_area(rows), list(unit = "%", max = 100, ref_line = 50), country = rv$country, country2 = rv$country2)
    })
  }
  PAGES[["B4"]] <<- list(title = "Fields of study",
    subtitle = paste("What do tertiary students study? Compare how students, new entrants and graduates",
      "are spread across fields of study, and how the share of women varies from one field to another."),
    ui = ui, server = server)
})

# ── B5: International student mobility ──────────────────────────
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
    sub <- latest_area_rows(sub)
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
        panel("ch_b5_inbound", "International students",
          kicker = "Inbound mobility",
          note = "International students as a share of all students enrolled at the selected level of tertiary education (%)",
          source = paste0(SRC, " — international students"), height = 1000,
          controls = pbtn_group("b5-inbound-lev", list(
            c("ISCED11_5", "Short-cycle tertiary"),
            c("ISCED11_6", "Bachelor's"),
            c("ISCED11_7", "Master's"),
            c("ISCED11_8", "Doctoral")
          ), "ISCED11_6")),
        panel("ch_b5_abroad", "National students enrolled abroad",
          kicker = "Outbound mobility",
          note = "Tertiary students enrolled abroad as a share of all tertiary students from the same country (%)",
          source = paste0(SRC, " — national students enrolled abroad"), height = 1000)
      ),
      div(class = "panel-grid",
        panel("ch_b5_origin", tagList("Where international students in ", hl_name(), " come from"),
          kicker = "Countries of origin",
          note = tagList("Ten largest countries of origin, as a share of all international tertiary students in ", hl_name(), " (%)"),
          source = paste0(SRC, " — international students by country of origin"), height = 500),
        panel("ch_b5_dest", tagList("Where students from ", hl_name(), " make up the largest share of international students"),
          kicker = "Host countries",
          note = tagList("Students from ", hl_name(), " as a share of all international tertiary students in each host country (%); ten largest shares"),
          source = paste0(SRC, " — international students by country of origin"), height = 500)
      ),
      territorial_panel()
    )
  }

  server <- function(input, output, session, rv) {

    # mobile_share: no all-tertiary aggregate is published — only single levels.
    output$ch_b5_inbound <- renderChart({
      lev <- input[["b5-inbound-lev"]] %||% "ISCED11_6"
      rows <- fetch_data("mobile_share", list(EDUCATION_LEV = lev, MEASURE = "ENRL", SEX = "_T"), start = "2015")
      barH(latest_by_area(rows), list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    # students_abroad: all dims pinned in the catalog — no filters needed beyond the flow key.
    output$ch_b5_abroad <- renderChart({
      rows <- fetch_data("students_abroad", list(), start = "2015")
      barH(latest_by_area(rows), list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    # mobile_origin: REF_AREA = host country; ORIGIN = country of origin; value = % of the
    # host's international students from each origin. Fetch all hosts (country-independent
    # for the snapshot) and filter in R; returning nationals (ORIGIN == host) are excluded.
    # The catalog pins mobile_origin to v1.0: v1.1 only publishes regional ORIGIN groups.
    output$ch_b5_origin <- renderChart({
      # audit-wildcard: ORIGIN (one bar per origin country)
      rows <- fetch_data("mobile_origin", list(), start = "2015")
      rows <- rows[rows$REF_AREA == rv$country & rows$ORIGIN != rv$country, , drop = FALSE]
      items <- top10_by_dim(rows, "ORIGIN")
      if (!nrow(items)) stop(paste("No data on countries of origin for", area_label(rv$country)))
      barH(items, list(unit = "%", decimals = 1, avg_note = FALSE), country = rv$country, country2 = rv$country2)
    })

    # Published host-side shares, filtered by origin; never estimated outbound shares.
    output$ch_b5_dest <- renderChart({
      co <- rv$country
      # audit-wildcard: ORIGIN (filtered to the highlight country below)
      rows <- fetch_data("mobile_origin", list(), start = "2015")
      rows <- rows[rows$ORIGIN == co & rows$REF_AREA != co, , drop = FALSE]
      items <- top10_by_dim(rows, "REF_AREA")
      if (!nrow(items)) stop(paste("No host-country data for", area_label(co)))
      barH(items, list(unit = "%", decimals = 1, avg_note = FALSE),
        country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["B5"]] <<- list(
    title = "International student mobility",
    subtitle = tagList("How mobile are tertiary students? See how many international students countries attract,",
      " how many of their own students study abroad, where international students in ", hl_name(),
      " come from, and in which host countries students from ", hl_name(), " are most present."),
    ui = ui, server = server
  )
})
