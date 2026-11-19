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
          c("Y6T14", "Ages 6–14"),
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
          c("Y6T14", "Ages 6–14"),
          c("Y15T19", "Ages 15–19"),
          c("Y20T24", "Ages 20–24"),
          c("Y25T29", "Ages 25–29")
        ), "Y15T19")),
      panel("ch_b1_rptr", "Share of students who repeat a grade — Women vs Men",
        kicker = "Grade Repetition",
        note = "Percentage of students who are repeaters within the same education level, by gender",
        source = paste0(SRC, " — repeaters"), height = 1000,
        controls = pbtn_group("b1-rptr-lev", list(
          c("ISCED11_1",  "Primary"),
          c("ISCED11_24", "Lower secondary (general)"),
          c("ISCED11_34", "Upper secondary general")
        ), "ISCED11_1"))
    )
  }

  server <- function(input, output, session, rv) {

    # enrol_rate: SEX/EDUCATION_LEV pinned to totals; AGE toggled. Since v1.1 the flow
    # also publishes EDUCATION_TYPE = ISCED11_OUT beside formal education (FE), so it
    # must be pinned or a country can return two competing rows.
    output$ch_b1_rate <- renderChart({
      age <- input[["b1-age"]] %||% "Y15T19"
      rows <- fetch_data("enrol_rate", list(EDUCATION_LEV = "_T", EDUCATION_TYPE = "FE", SEX = "_T", AGE = age), start = "2015")
      lat <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year, stringsAsFactors = FALSE)
      barH(items, list(unit = "%", max = 100, decimals = 1), country = rv$country, country2 = rv$country2)
    })

    # Trend: highlight country vs OECD (and compare, if set) — no EU average for this flow.
    output$ch_b1_trend <- renderChart({
      age <- input[["b1-trend-age"]] %||% "Y15T19"
      co <- rv$country; cc <- rv$country2
      rows <- fetch_data("enrol_rate",
        list(EDUCATION_LEV = "_T", EDUCATION_TYPE = "FE", SEX = "_T", AGE = age),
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
    # repeaters: SEX has only F/M (no total) — grouped bars, sorted by women's share.
    output$ch_b1_rptr <- renderChart({
      lev <- input[["b1-rptr-lev"]] %||% "ISCED11_1"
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

  PAGES[["B1"]] <<- list(
    title = "Enrolment Across the Life Course",
    subtitle = paste("Who is in education, and at what age?",
      "Compare enrolment rates from early childhood through adulthood across OECD countries,",
      "track participation over time, and compare grade repetition by education level and gender."),
    ui = ui, server = server
  )
})

# ── B2: Upper Secondary & VET ─────────────────────────────────────
local({

  ui <- function() {
    tagList(
      panel("ch_b2_dist", "Distribution of vocational students across education levels",
        kicker = "VET Distribution",
        note = "Students at the selected level as % of all vocational students across education levels",
        source = paste0(SRC, " — vet_dist"), height = 1000,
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
      panel("ch_b2_share", "Combined school-and-work-based VET by country",
        kicker = "VET Programme Type",
        note = "% of vocational students at the selected level in combined school-and-work-based programmes",
        source = paste0(SRC, " — vet_share"), height = 1000,
        controls = pbtn_group("b2-share-lev", list(
          c("ISCED11_35SW", "Upper secondary"),
          c("ISCED11_45SW", "Post-secondary non-tertiary"),
          c("ISCED11_55SW", "Short-cycle tertiary")
        ), "ISCED11_35SW"))
    )
  }

  server <- function(input, output, session, rv) {

    output$ch_b2_dist <- renderChart({
      lev <- input[["b2-dist-lev"]] %||% "ISCED11_35"
      sex <- input[["b2-dist-sex"]] %||% "_T"
      rows <- fetch_data("vet_dist", list(EDUCATION_LEV = lev, SEX = sex), start = "2015")
      items <- latest_by_area(rows)
      barH(items, list(unit = "%", max = 100, decimals = 1), country = rv$country, country2 = rv$country2)
    })

    output$ch_b2_share <- renderChart({
      lev <- input[["b2-share-lev"]] %||% "ISCED11_35SW"
      rows <- fetch_data("vet_share", list(EDUCATION_LEV = lev, SEX = "_T"), start = "2015")
      barH(latest_by_area(rows), list(unit = "%", max = 100, decimals = 1),
        country = rv$country, country2 = rv$country2)
    })


  }

  PAGES[["B2"]] <<- list(
    title = "Upper Secondary & VET",
    subtitle = paste("How is vocational education organised across countries?",
      "See how vocational students are distributed across education levels,",
      "how VET at each level splits between school-based and combined",
      "school-and-work-based programmes."),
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
        note = "Share of tertiary students enrolled in public and private institutions (%). Complete same-year distributions only; totals over 0.2 percentage points from 100 omitted, including non-additive averages.",
        source = paste0(SRC, " — inst_share"), height = 1000,
        controls = pbtn_group("b3-inst-lev", list(
          c("ISCED11_6", "Bachelor's level"),
          c("ISCED11_7", "Master's level"),
          c("ISCED11_8", "Doctoral level")
        ), "ISCED11_6")),
      panel("ch_b3_meanage", "Mean age of new tertiary entrants by country",
        kicker = "Age at Entry",
        note = "Average age (in years) of new entrants to the selected tertiary level, not necessarily first-time tertiary entrants. Each country shows its latest reported observation since 2015; reference years appear in the chart tooltips",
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
      parts <- common_latest(list(rPub, rPriv))
      mPub <- parts[[1]]; mPriv <- parts[[2]]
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

# ── B4: What students study ─────────────────────────────────────
local({
  FIELDS <- c("F01", "F02", "F03", "F04", "F05", "F06", "F07", "F08", "F09", "F10")
  field_choices <- function() lapply(FIELDS, function(code) c(code,
    sub(" \\(broad field level\\)", "", FLOWS$field_share$codes$EDUCATION_FIELD[[code]])))
  ui <- function() tagList(
    div(class = "panel", div(class = "panel-head",
      div(h3(class = "panel-title", "Choose a field and education level"),
        p("Both charts compare all reporting countries for these selections.")),
      pbtn_group("b4-field", field_choices(), "F07"),
      pbtn_group("b4-lev", list(c("ISCED11_5T8", "All tertiary"),
        c("ISCED11_5", "Short-cycle tertiary"), c("ISCED11_6", "Bachelor's"),
        c("ISCED11_7", "Master's"), c("ISCED11_8", "Doctoral")), "ISCED11_5T8"))),
    panel("ch_b4_field", "Students in the selected field of study by country",
      kicker = "Field of study", note = "Share of enrolled students, new entrants or graduates in the selected field (%)",
      source = paste0(SRC, " — grad_field"), height = 1000,
      controls = pbtn_group("b4-field-measure", list(c("ENRL", "Enrolled"),
        c("NENT", "New entrants"), c("GRAD", "Graduates")), "ENRL")),
    panel("ch_b4_gender", "Share of women among new tertiary entrants in the selected field",
      kicker = "Women by field", note = "Women as a percentage of all new entrants within the selected field and education level",
      source = paste0(SRC, " — field_share"), height = 1000)
  )
  server <- function(input, output, session, rv) {
    output$ch_b4_field <- renderChart({
      field <- input[["b4-field"]] %||% "F07"
      lev <- input[["b4-lev"]] %||% "ISCED11_5T8"
      measure <- input[["b4-field-measure"]] %||% "ENRL"
      rows <- fetch_data("grad_field", list(EDUCATION_LEV = lev, EDUCATION_FIELD = field,
        MEASURE = measure, MOBILITY = "_T", SEX = "_T"), start = "2015")
      lat <- latest_by_area(rows)
      barH(lat, list(unit = "%", max = 100), country = rv$country, country2 = rv$country2)
    })
    output$ch_b4_gender <- renderChart({
      field <- input[["b4-field"]] %||% "F07"
      lev <- input[["b4-lev"]] %||% "ISCED11_5T8"
      rows <- fetch_data("field_share", list(EDUCATION_LEV = lev, EDUCATION_FIELD = field,
        MEASURE = "NENT", MOBILITY = "_T", SEX = "F"), start = "2015")
      lat <- latest_by_area(rows)
      barH(lat, list(unit = "%", max = 100), country = rv$country, country2 = rv$country2)
    })
  }
  PAGES[["B4"]] <<- list(title = "What students study",
    subtitle = "Compare fields of study and the share of women among new entrants across countries. The field and education level selections apply to both charts.",
    ui = ui, server = server)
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
        panel("ch_b5_inbound", "Mobile students as a share of enrolment by country",
          kicker = "Inbound Mobility",
          note = "International/mobile students as % of all students enrolled at that level, including homecoming nationals",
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
        note = "Top 10 foreign origins, latest year (% of all mobile tertiary students, including homecoming nationals in the denominator)",
        source = paste0(SRC, " — mobile_origin"), height = 500),
      panel("ch_b5_dest", textOutput("b5_dest_title", inline = TRUE),
        kicker = "Students from the Highlight Country",
        note = paste("Top 10 reporting host countries by the published share of their mobile tertiary students",
                     "who come from the highlight country. Each percentage uses that host's mobile students as its denominator."),
        source = paste0(SRC, " — mobile_origin"), height = 500),
      methodology_notes(disclaimers = TRUE)
    )
  }

  server <- function(input, output, session, rv) {

    output$b5_dest_title <- renderText(paste("Students from", area_label(rv$country), "as a share of host mobile students"))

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
    # The catalog pins mobile_origin to v1.0: v1.1 only publishes regional ORIGIN groups.
    output$ch_b5_origin <- renderChart({
      # audit-wildcard: ORIGIN (one bar per origin country)
      rows <- fetch_data("mobile_origin", list(), start = "2015")
      rows <- rows[rows$REF_AREA == rv$country & rows$ORIGIN != rv$country, , drop = FALSE]
      items <- top10_by_dim(rows, "ORIGIN")
      if (!nrow(items)) stop(paste("No origin data available for", area_label(rv$country)))
      barH(items, list(unit = "%", decimals = 1), country = rv$country, country2 = rv$country2)
    })

    # Published host-side shares, filtered by origin; never estimated outbound shares.
    output$ch_b5_dest <- renderChart({
      co <- rv$country
      # audit-wildcard: ORIGIN (filtered to the highlight country below)
      rows <- fetch_data("mobile_origin", list(), start = "2015")
      rows <- rows[rows$ORIGIN == co & rows$REF_AREA != co, , drop = FALSE]
      items <- top10_by_dim(rows, "REF_AREA")
      if (!nrow(items)) stop(paste("No host-country data available for", area_label(co)))
      barH(items, list(unit = "% of host mobile students", decimals = 1),
        country = rv$country, country2 = rv$country2)
    })
  }

  PAGES[["B5"]] <<- list(
    title = "International Student Mobility",
    subtitle = paste("How mobile are tertiary students across borders?",
      "See which countries attract the most international students,",
      "how many national students study abroad, where mobile students in",
      "the highlight country come from, and their published shares of each host's mobile students."),
    ui = ui, server = server
  )
})
