# Country Profile — an automated "country note": headline indicators with rank,
# OECD comparison, sparklines, generated narrative, and closest-system matches.
# Port of js/pages/profile.js. Unlike the chart pages, this page renders plain
# HTML/SVG (via renderPanelUI), not echarts4r — there is no chart output here.

local({

  # Headline indicators. One query each (all countries, from 2005) feeds the latest
  # value, the OECD comparison, the rank distribution and the sparkline.
  # dir: 'high' = higher is better, 'low' = lower is better, 'neutral' = no value judgement.
  INDICATORS <- list(
    list(id = "tert", label = "Tertiary attainment, 25–34",
      unit = "%", dec = 1, dir = "high", page = "A1",
      flow = "attainment",
      filters = list(SEX = "_T", AGE = "Y25T34", ATTAINMENT_LEV = "ISCED11A_5T8"),
      sentence = function(v, c) paste0(v, " of young adults in ", c, " hold a tertiary qualification")),
    list(id = "neet", label = "NEET rate, 18–24",
      unit = "%", dec = 1, dir = "low", page = "A2",
      flow = "neet",
      filters = list(SEX = "_T", AGE = "Y18T24", ATTAINMENT_LEV = "_T",
                     EDU_STATUS = "NED", LABOUR_FORCE_STATUS = "NE"),
      sentence = function(v, c) paste0(v, " of 18–24 year-olds are not in employment, education or training")),
    list(id = "emp", label = "Employment rate, tertiary-educated",
      unit = "%", dec = 1, dir = "high", page = "A3",
      flow = "emp_rate",
      filters = list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_5T8"),
      sentence = function(v, c) paste0(v, " of tertiary-educated adults are employed")),
    list(id = "premium", label = "Earnings premium, tertiary",
      unit = "", dec = 0, dir = "high", page = "A4",
      noteUnit = "index, upper secondary = 100",
      flow = "earn_rel",
      filters = list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_5T8", WORK_TIME_ARNGMNT = "_T"),
      sentence = function(v, c) paste0("tertiary graduates earn ", v, " for every 100 earned by upper-secondary workers")),
    list(id = "spend", label = "Spending per student",
      unit = "USD", dec = 0, dir = "neutral", page = "C1",
      noteUnit = "USD PPP, primary to tertiary",
      flow = "exp_per_student",
      filters = list(EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU",
                     EXPENDITURE_TYPE = "DIR_EXP", PRICE_BASE = "V", UNIT_MEASURE = "USD_PPP_ST"),
      sentence = function(v, c) paste0(c, " spends ", v, " per student per year (USD, purchasing-power adjusted)")),
    list(id = "gdp", label = "Education spending, share of GDP",
      unit = "%", dec = 2, dir = "neutral", page = "C2",
      flow = "exp_gdp",
      filters = list(EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU"),
      sentence = function(v, c) paste0(v, " of GDP goes to primary-to-tertiary education")),
    list(id = "pub", label = "Government share of funding",
      unit = "%", dec = 1, dir = "neutral", page = "C3",
      flow = "fund_source",
      filters = list(EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = "S13", EXP_DESTINATION = "INST_EDU",
                     UNIT_MEASURE = "PT_EXP", PRICE_BASE = "_Z"),
      sentence = function(v, c) paste0(v, " of education funding comes from government")),
    list(id = "sal", label = "Teacher salary (actual, lower secondary)",
      unit = "USD", dec = 0, dir = "high", page = "D3",
      noteUnit = "USD PPP, age 25–64, public institutions",
      flow = "sal_actual",
      filters = list(UNIT_MEASURE = "USD_PPP", EDUCATION_LEV = "ISCED11_24", AGE = "Y25T64", SEX = "_T"),
      sentence = function(v, c) paste0("lower-secondary teachers earn ", v, " per year (USD, purchasing-power adjusted)")),
    list(id = "salrel", label = "Teacher pay vs other graduates",
      unit = "", dec = 2, dir = "high", page = "D3",
      noteUnit = "ratio vs tertiary-educated workers, 15 yrs exp.",
      flow = "sal_sta_rel",
      filters = list(MEASURE = "SAL_STA_REL_TER", UNIT_MEASURE = "FCTR_EARN_FT_TER",
                     EDUCATION_LEV = "ISCED11_24", PERS_QUAL_LEV = "TYP_EXP", PERS_EXP_LEV = "EXP15"),
      sentence = function(v, c) paste0("teachers earn ", v, "× what other tertiary-educated workers earn")),
    list(id = "ratio", label = "Students per teacher, primary",
      unit = "", dec = 1, dir = "low", page = "D1",
      noteUnit = "students per teaching staff",
      flow = "stu_teacher_ratio",
      filters = list(EDUCATION_LEV = "ISCED11_1", INST_TYPE_EDU = "INST_EDU"),
      sentence = function(v, c) paste0("primary schools have ", v, " students per teacher")),
    list(id = "mob", label = "International students (bachelor’s)",
      unit = "%", dec = 1, dir = "neutral", page = "B5",
      flow = "mobile_share",
      filters = list(EDUCATION_LEV = "ISCED11_6", MEASURE = "ENRL", SEX = "_T"),
      sentence = function(v, c) paste0(v, " of bachelor’s students come from abroad")),
    list(id = "vet", label = "VET share, upper secondary",
      unit = "%", dec = 1, dir = "neutral", page = "B2",
      flow = "vet_dist",
      filters = list(EDUCATION_LEV = "ISCED11_35", SEX = "_T"),
      sentence = function(v, c) paste0(v, " of upper-secondary students are in vocational programmes"))
  )

  # ── ordinal suffix: 1st, 2nd, 3rd, 4th, 11th, 21st, … (standard rule; equivalent
  # to the JS `ord()`, which reaches the same result via array-index arithmetic) ──
  ord <- function(n) {
    m <- n %% 100
    if (m >= 11 && m <= 13) return(paste0(n, "th"))
    suf <- switch(as.character(n %% 10), "1" = "st", "2" = "nd", "3" = "rd", "th")
    paste0(n, suf)
  }

  # per-indicator stats computed from one query's rows, for highlight country `co`
  # and (optional) compare country `cc`
  analyse <- function(rows, ind, co, cc) {
    latest <- latest_by_area(rows)
    is_ctry <- if (nrow(latest)) vapply(latest$code, is_country, logical(1)) else logical(0)
    dist <- latest[is_ctry, , drop = FALSE]
    values <- dist$value[!is.na(dist$value)]
    n <- length(values)
    mean_v <- if (n > 0) mean(values) else NA_real_
    sd_v   <- if (n > 1) stats::sd(values) else NA_real_
    sorted_vals <- if (ind$dir == "low") sort(values) else sort(values, decreasing = TRUE)
    rank_of <- function(v) {
      if (is.na(v)) return(NA_integer_)
      i <- match(v, sorted_vals)
      if (is.na(i)) NA_integer_ else i
    }

    v     <- lba_value(latest, co)
    year  <- lba_year(latest, co)
    v2    <- if (!is.null(cc)) lba_value(latest, cc) else NA_real_
    year2 <- if (!is.null(cc)) lba_year(latest, cc) else NA_character_
    oecd  <- lba_value(latest, "OECD")
    z <- if (!is.na(v) && !is.na(sd_v) && sd_v > 0) (v - mean_v) / sd_v else NA_real_

    z_by_country <- if (nrow(dist)) {
      zv <- if (!is.na(sd_v) && sd_v > 0) (dist$value - mean_v) / sd_v else rep(NA_real_, nrow(dist))
      stats::setNames(as.list(zv), dist$code)
    } else list()

    list(
      v = v, year = year, v2 = v2, year2 = year2, oecd = oecd,
      n = n, rank = rank_of(v), rank2 = rank_of(v2), mean = mean_v, sd = sd_v, z = z,
      zByCountry = z_by_country,
      spark  = by_year(rows, co),
      spark2 = if (!is.null(cc)) by_year(rows, cc) else NULL
    )
  }

  # inline-SVG sparkline; returns a raw HTML string (caller wraps in HTML())
  spark_svg <- function(spark, spark2) {
    vs <- spark$values
    if (is.null(vs) || length(vs) < 3) return('<span class="pf-nospark">—</span>')
    vs2 <- if (!is.null(spark2) && !is.null(spark2$values) && length(spark2$values) >= 3) spark2$values else NULL
    all_v <- if (!is.null(vs2)) c(vs, vs2) else vs
    mn <- min(all_v); mx <- max(all_v)
    rng <- if ((mx - mn) == 0) 1 else (mx - mn)
    W <- 110; H <- 30
    line_pts <- function(values) {
      n <- length(values)
      paste(vapply(seq_along(values), function(i) {
        x <- round(((i - 1) / (n - 1)) * W, 2)
        y <- round(H - 3 - ((values[i] - mn) / rng) * (H - 6), 2)
        paste0(x, ",", y)
      }, character(1)), collapse = " ")
    }
    pts <- line_pts(vs)
    last_xy <- strsplit(tail(strsplit(pts, " ")[[1]], 1), ",")[[1]]
    lx <- last_xy[1]; ly <- last_xy[2]
    second <- if (!is.null(vs2))
      sprintf('<polyline points="%s" fill="none" stroke="#00877A" stroke-width="1.5" opacity="0.85"/>', line_pts(vs2))
    else ""
    sprintf(
      '<svg class="pf-spark" width="%d" height="%d" viewBox="0 0 %d %d">%s<polyline points="%s" fill="none" stroke="#E87722" stroke-width="1.5"/><circle cx="%s" cy="%s" r="2.4" fill="#E87722"/></svg>',
      W, H, W, H, second, pts, lx, ly)
  }

  rank_chip <- function(rank, n, ind) {
    if (is.na(rank)) return("")
    word <- if (ind$dir == "low") "lowest" else "highest"
    cls  <- if (rank <= ceiling(n / 4)) "top" else if (rank > n - ceiling(n / 4)) "bottom" else "mid"
    sprintf('<span class="pf-rank pf-rank-%s">%s %s of %d</span>', cls, ord(rank), word, n)
  }

  card <- function(ind, a, co, cc) {
    unit <- if (ind$unit == "USD") "" else ind$unit
    fmt_val <- function(v) {
      if (is.na(v)) return("—")
      if (ind$unit == "USD") fmt(v, ind$dec) else paste0(fmt(v, ind$dec), if (nzchar(unit)) paste0(" ", unit) else "")
    }

    value_block <- if (!is.null(cc)) {
      sprintf(
        '<div class="pf-duel">
          <div class="pf-duelrow pf-duel-a">
            <span class="pf-duelname">%s</span>
            <span class="pf-val pf-val-a">%s</span>
            %s
          </div>
          <div class="pf-duelrow pf-duel-b">
            <span class="pf-duelname">%s</span>
            <span class="pf-val pf-val-b">%s</span>
            %s
          </div>
        </div>',
        area_label(co), fmt_val(a$v), rank_chip(a$rank, a$n, ind),
        area_label(cc), fmt_val(a$v2), rank_chip(a$rank2, a$n, ind))
    } else {
      sprintf(
        '<div class="pf-valrow">
          <span class="pf-val">%s</span>
          %s
        </div>',
        fmt_val(a$v), if (!is.na(a$year)) sprintf('<span class="pf-year">%s</span>', a$year) else "")
    }

    sprintf(
      '<div class="pf-card" data-page="%s" onclick="eagGoPage(\'%s\')" title="Open %s">
        <div class="pf-label">%s</div>
        %s
        <div class="pf-comparow">
          %s
          %s
        </div>
        <div class="pf-bottomrow">
          %s
          %s
        </div>
        %s
      </div>',
      ind$page, ind$page, ind$page,
      ind$label,
      value_block,
      if (!is.na(a$oecd)) sprintf('<span class="pf-oecd">OECD %s</span>', fmt(a$oecd, ind$dec)) else "",
      if (!is.null(cc) && !is.na(a$year)) sprintf('<span class="pf-year">%s</span>', a$year) else "",
      if (is.null(cc)) rank_chip(a$rank, a$n, ind) else "",
      spark_svg(a$spark, a$spark2),
      if (!is.null(ind$noteUnit)) sprintf('<div class="pf-unitnote">%s</div>', ind$noteUnit) else "")
  }

  standout_html <- function(results, co) {
    keep <- Filter(function(r) !is.na(r$a$z) && r$a$n >= 15, results)
    if (length(keep)) {
      keep <- keep[order(-abs(vapply(keep, function(r) r$a$z, numeric(1))))]
      keep <- keep[seq_len(min(4, length(keep)))]
    }
    if (!length(keep)) return('<p class="pf-none">Not enough data to compute.</p>')
    c_lab <- area_label(co)
    lis <- vapply(keep, function(r) {
      ind <- r$ind; a <- r$a
      above <- a$v > a$mean
      strength <- if (abs(a$z) > 1.6) "far " else if (abs(a$z) > 0.9) "well " else "somewhat "
      dir_word <- if (above) "above" else "below"
      v_txt <- if (ind$unit == "USD") paste0(fmt(a$v, ind$dec), " USD")
               else paste0(fmt(a$v, ind$dec), if (nzchar(ind$unit)) paste0(" ", ind$unit) else "")
      sprintf(
        '<li onclick="eagGoPage(\'%s\')"><strong>%s</strong> — %s, %s%s the OECD average of %s%s <span class="pf-golink">%s →</span></li>',
        ind$page, ind$label, ind$sentence(v_txt, c_lab), strength, dir_word,
        fmt(a$mean, ind$dec), if (ind$unit == "%") " %" else "", ind$page)
    }, character(1))
    paste0('<ul class="pf-standout">', paste(lis, collapse = ""), '</ul>')
  }

  similar_html <- function(results, co) {
    others <- character(0)
    for (r in results) others <- union(others, names(r$a$zByCountry))
    others <- setdiff(others, co)
    dists <- list()
    for (c in others) {
      sum_sq <- 0; n <- 0
      for (r in results) {
        z_mine  <- r$a$zByCountry[[co]]
        z_other <- r$a$zByCountry[[c]]
        if (!is.null(z_mine) && !is.null(z_other) && !is.na(z_mine) && !is.na(z_other)) {
          sum_sq <- sum_sq + (z_mine - z_other)^2
          n <- n + 1
        }
      }
      if (n >= 7) dists[[length(dists) + 1]] <- list(c = c, d = sqrt(sum_sq / n))
    }
    if (length(dists) < 3) return('<p class="pf-none">Not enough overlapping data.</p>')
    top <- dists[order(vapply(dists, function(x) x$d, numeric(1)))][1:3]
    names_html <- vapply(top, function(t) paste0("<strong>", area_label(t$c), "</strong>"), character(1))
    joined <- if (length(names_html) > 1) {
      paste0(paste(names_html[-length(names_html)], collapse = ", "), " and ", names_html[length(names_html)])
    } else names_html[1]
    sprintf(
      '<p class="pf-similar">Across these headline indicators, the education systems most similar to <strong>%s</strong> are %s.</p>',
      area_label(co), joined)
  }

  # Self-contained HTML country brief (no external dependencies beyond an optional
  # webfont): header + indicator cards + narrative + peers, styled with an inlined
  # subset of the app's .pf-* CSS. Card onclick handlers are stripped — the brief is
  # a document, not an app.
  brief_html <- function(res, co, cc) {
    cards <- paste0(vapply(res, function(r) card(r$ind, r$a, co, cc), character(1)), collapse = "")
    body <- paste0(
      '<header><div class="b-pub">Education at a Glance — Country Brief</div><h1>',
      area_label(co), if (!is.null(cc)) paste0(" <span class='b-vs'>compared with</span> ", area_label(cc)), '</h1></header>',
      '<h2>Headline indicators</h2><div class="pf-grid">', cards, '</div>',
      '<h2>What stands out</h2>', standout_html(res, co),
      '<h2>Closest education systems</h2>', similar_html(res, co),
      '<footer>Generated ', format(Sys.Date(), "%d %B %Y"),
      ' · Data: OECD Data Explorer (SDMX API, agency OECD.EDU.IMEP) · Unofficial companion to the annual <em>Education at a Glance</em>.</footer>')
    body <- gsub(' onclick="[^"]*"', '', body)
    paste0('<!DOCTYPE html><html lang="en"><head><meta charset="utf-8">',
      '<title>EAG Country Brief — ', area_label(co), '</title>',
      '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Source+Sans+3:wght@400;600;700;800&display=swap">',
      '<style>
        body{font-family:"Source Sans 3",system-ui,sans-serif;color:#1A2733;margin:0;padding:0 0 40px;background:#fff}
        header{background:#003865;color:#fff;padding:26px 40px;margin-bottom:26px}
        .b-pub{font-size:12px;font-weight:700;text-transform:uppercase;letter-spacing:.08em;opacity:.75;margin-bottom:6px}
        h1{margin:0;font-size:28px} .b-vs{font-weight:400;font-size:17px;opacity:.75}
        h2{font-size:15px;color:#003865;text-transform:uppercase;letter-spacing:.06em;margin:28px 40px 12px}
        .pf-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(230px,1fr));gap:14px;margin:0 40px}
        .pf-card{border:1px solid #E1E5EA;border-radius:6px;padding:12px 14px 10px;display:flex;flex-direction:column;gap:4px;break-inside:avoid}
        .pf-label{font-size:11.5px;font-weight:700;color:#6D6E71;text-transform:uppercase;letter-spacing:.05em;line-height:1.3}
        .pf-valrow{display:flex;align-items:baseline;gap:8px}
        .pf-val{font-size:24px;font-weight:800;color:#003865;font-variant-numeric:tabular-nums}
        .pf-year{font-size:11px;color:#8493A0}
        .pf-comparow{display:flex;gap:10px;font-size:12px;min-height:16px} .pf-oecd{color:#6D6E71}
        .pf-bottomrow{display:flex;align-items:center;justify-content:space-between;gap:8px;margin-top:2px}
        .pf-rank{font-size:11px;font-weight:700;border-radius:10px;padding:2px 8px;white-space:nowrap}
        .pf-rank-top{background:#E3F2EC;color:#00694A}.pf-rank-mid{background:#EEF1F4;color:#45525E}.pf-rank-bottom{background:#FBEAE5;color:#B7472A}
        .pf-nospark{color:#C6CDD4;font-size:12px} .pf-unitnote{font-size:10.5px;color:#8493A0}
        .pf-duel{display:flex;flex-direction:column;gap:2px} .pf-duelrow{display:flex;align-items:baseline;gap:8px}
        .pf-duelname{font-size:12px;font-weight:600;min-width:72px;color:#45525E;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
        .pf-duel .pf-val{font-size:19px} .pf-val-a{color:#E87722}.pf-val-b{color:#00877A}
        .pf-standout{margin:0 40px;padding-left:18px} .pf-standout li{font-size:13.5px;line-height:1.55;margin-bottom:10px}
        .pf-golink{color:#0070CC;font-weight:600;font-size:12px;white-space:nowrap}
        .pf-similar{font-size:14px;line-height:1.6;margin:0 40px} .pf-none{color:#6D6E71;font-size:13px;margin:0 40px}
        footer{margin:34px 40px 0;padding-top:14px;border-top:1px solid #E1E5EA;font-size:11.5px;color:#8493A0}
        @media print{.pf-grid{grid-template-columns:repeat(3,1fr)}}
      </style></head><body>', body, '</body></html>')
  }

  ui <- function() {
    tagList(
      uiOutput("pf_head"),
      div(class = "panel pf-panel",
        div(class = "panel-head",
          div(
            div(class = "panel-kicker", "Headline indicators"),
            h3(class = "panel-title", textOutput("pf_title", inline = TRUE)),
            div(class = "panel-note", "Click any card to open the full indicator page. Sparklines show the trend since 2005.")
          ),
          downloadLink("pf_brief", "Download country brief", class = "pbtn pf-print"),
          tags$button(class = "pbtn", onclick = "window.print()", "Print")
        ),
        div(class = "panel-body",
          shinycssloaders::withSpinner(
            uiOutput("pf_grid"), type = 7, color = "#0070CC", size = 0.7,
            caption = tags$span(class = "spin-cap", "Assembling country profile…"))
        ),
        div(class = "panel-src", paste0("Source: ", SRC))
      ),
      div(class = "panel-grid",
        div(class = "panel",
          div(class = "panel-head",
            div(
              div(class = "panel-kicker", "Narrative"),
              h3(class = "panel-title", "What stands out"),
              div(class = "panel-note", "The indicators where this country deviates most from the OECD average.")
            )),
          div(class = "panel-body", uiOutput("pf_standout"))),
        div(class = "panel",
          div(class = "panel-head",
            div(
              div(class = "panel-kicker", "Peers"),
              h3(class = "panel-title", "Closest education systems"),
              div(class = "panel-note", "Nearest neighbours on the standardized headline-indicator profile.")
            )),
          div(class = "panel-body", uiOutput("pf_similar")))
      )
    )
  }

  server <- function(input, output, session, rv) {

    # Fetch every headline indicator (all countries, from 2005) and analyse it for
    # the current highlight/compare selection. A failed/empty indicator is dropped
    # rather than failing the whole profile (mirrors the JS Promise.allSettled).
    results <- reactive({
      co <- rv$country; cc <- rv$country2
      out <- list()
      for (ind in INDICATORS) {
        rows <- tryCatch(fetch_data(ind$flow, ind$filters, start = "2005"), error = function(e) NULL)
        if (!is.null(rows) && nrow(rows)) {
          a <- tryCatch(analyse(rows, ind, co, cc), error = function(e) NULL)
          if (!is.null(a)) out[[length(out) + 1]] <- list(ind = ind, a = a)
        }
      }
      out
    })

    output$pf_title <- renderText({
      co <- rv$country; cc <- rv$country2
      paste0(area_label(co), if (!is.null(cc)) paste0(" — compared with ", area_label(cc)) else "")
    })

    # Compare banner: an active status when comparing, otherwise a visible prompt so
    # the "Compare with" control (top bar) is easy to discover from this page.
    output$pf_head <- renderPanelUI({
      cc <- rv$country2
      cls <- paste0("pf-head pf-compare-banner", if (!is.null(cc)) " is-on" else "")
      inner <- if (!is.null(cc)) {
        sprintf(
          '<span class="pf-cmp-dot"></span>Comparing <strong>%s</strong> with <strong>%s</strong> — every card shows both. <button class="pf-cmp-clear" onclick="eagClearCompare()">Clear</button>',
          area_label(rv$country), area_label(cc))
      } else {
        '<span class="pf-cmp-dot"></span>Add a second country with <strong>“Compare with”</strong> in the bar above to see the two side by side on every indicator.'
      }
      div(class = cls, HTML(inner))
    })

    output$pf_grid <- renderPanelUI({
      res <- results()
      if (!length(res))
        return(div(class = "pf-none", "No data received — the OECD API may be rate-limiting; retry in a minute."))
      co <- rv$country; cc <- rv$country2
      div(class = "pf-grid",
          HTML(paste0(vapply(res, function(r) card(r$ind, r$a, co, cc), character(1)), collapse = "")))
    })

    output$pf_standout <- renderPanelUI({
      res <- results()
      if (!length(res)) return(HTML('<p class="pf-none">Not enough data to compute.</p>'))
      HTML(standout_html(res, rv$country))
    })

    output$pf_similar <- renderPanelUI({
      res <- results()
      if (!length(res)) return(HTML('<p class="pf-none">Not enough overlapping data.</p>'))
      HTML(similar_html(res, rv$country))
    })

    # Self-contained HTML country brief (openable anywhere, prints cleanly to PDF).
    output$pf_brief <- downloadHandler(
      filename = function() {
        paste0("eag-country-brief-", tolower(rv$country),
               if (!is.null(rv$country2)) paste0("-vs-", tolower(rv$country2)), ".html")
      },
      content = function(file) {
        con <- file(file, open = "w", encoding = "UTF-8")
        on.exit(close(con))
        writeLines(brief_html(results(), rv$country, rv$country2), con)
      }
    )
  }

  PAGES[["profile"]] <<- list(
    title = "Country Profile",
    subtitle = paste("An automated country note: where the highlight country stands on the headline",
      "indicators of Education at a Glance — values, OECD comparison, rank and trend —",
      "with the most striking findings summarised in plain language."),
    ui = ui, server = server
  )
})
