# Country Profile: OECD-published observations, reference years and trends.

local({

  # Headline indicators. One query each (all countries, from 2005) feeds the latest
  # value, the published OECD comparison and the sparkline.
  # dir: 'high' = higher is better, 'low' = lower is better, 'neutral' = no value judgement.
  INDICATORS <- list(
    list(id = "tert", label = "Tertiary attainment, 25-34 year-olds",
      unit = "%", dec = 1, dir = "high", page = "A1",
      noteUnit = "share of 25-34 year-olds with a tertiary qualification",
      flow = "attainment",
      filters = list(SEX = "_T", AGE = "Y25T34", ATTAINMENT_LEV = "ISCED11A_5T8")),
    list(id = "neet", label = "NEET rate, 18-24 year-olds",
      unit = "%", dec = 1, dir = "low", page = "A2",
      noteUnit = "share of 18-24 year-olds not in employment, education or training",
      flow = "neet",
      filters = list(SEX = "_T", AGE = "Y18T24", ATTAINMENT_LEV = "_T",
                     EDU_STATUS = "NED", LABOUR_FORCE_STATUS = "NE")),
    list(id = "emp", label = "Employment rate of tertiary-educated adults",
      unit = "%", dec = 1, dir = "high", page = "A3",
      noteUnit = "25-64 year-olds with a tertiary qualification",
      flow = "emp_rate",
      filters = list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_5T8")),
    list(id = "premium", label = "Earnings advantage of tertiary-educated workers",
      unit = "", dec = 0, dir = "high", page = "A4",
      noteUnit = "earnings of 25-64 year-old workers with tertiary education relative to those with upper secondary education (= 100)",
      flow = "earn_rel",
      filters = list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_5T8", WORK_TIME_ARNGMNT = "_T")),
    list(id = "spend", label = "Expenditure per student",
      unit = "USD", dec = 0, dir = "neutral", page = "C1",
      noteUnit = "per full-time equivalent student, primary to tertiary education, USD converted using PPPs",
      flow = "exp_per_student",
      filters = list(EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU",
                     EXPENDITURE_TYPE = "DIR_EXP", PRICE_BASE = "V", UNIT_MEASURE = "USD_PPP_ST")),
    list(id = "gdp", label = "Expenditure on education as a share of GDP",
      unit = "%", dec = 1, dir = "neutral", page = "C1",
      noteUnit = "expenditure on educational institutions, primary to tertiary education",
      flow = "exp_full",
      filters = EXP_GDP_FILTERS("ISCED11_1T8", "_T")),
    list(id = "pub", label = "Share of expenditure from government sources",
      unit = "%", dec = 1, dir = "neutral", page = "C1",
      noteUnit = "expenditure on educational institutions after transfers, primary to tertiary education",
      flow = "fund_source",
      filters = list(EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = "S13", EXP_DESTINATION = "INST_EDU",
                     UNIT_MEASURE = "PT_EXP", PRICE_BASE = "_Z", Q_SHEET = "SOURCE")),
    list(id = "sal", label = "Teachers' actual salaries, lower secondary",
      unit = "USD", dec = 0, dir = "high", page = "D3",
      noteUnit = "teachers aged 25-64 in general programmes, public institutions, USD converted using PPPs",
      flow = "sal_actual",
      filters = list(UNIT_MEASURE = "USD_PPP", EDUCATION_LEV = "ISCED11_24", AGE = "Y25T64", SEX = "_T")),
    list(id = "salrel", label = "Teachers' salaries relative to tertiary-educated workers",
      unit = "", dec = 2, dir = "high", page = "D3",
      noteUnit = "ratio of lower secondary teachers' actual salaries to the earnings of full-time, full-year tertiary-educated workers",
      flow = "sal_act_rel",
      filters = list(MEASURE = "SAL_ACT_REL_TER", UNIT_MEASURE = "FCTR_EARN_FT_TER",
                     EDUCATION_LEV = "ISCED11_24", AGE = "Y25T64", SEX = "_T")),
    list(id = "ratio", label = "Ratio of students to teaching staff, primary",
      unit = "", dec = 1, dir = "low", page = "D1",
      noteUnit = "students per teacher, all institutions",
      flow = "stu_teacher_ratio",
      filters = list(EDUCATION_LEV = "ISCED11_1", INST_TYPE_EDU = "INST_EDU")),
    list(id = "mob", label = "International students, bachelor's level",
      unit = "%", dec = 1, dir = "neutral", page = "B5",
      noteUnit = "share of all students enrolled at bachelor's or equivalent level",
      flow = "mobile_share",
      filters = list(EDUCATION_LEV = "ISCED11_6", MEASURE = "ENRL", SEX = "_T")),
    list(id = "vet", label = "Upper secondary VET students in combined school- and work-based programmes",
      unit = "%", dec = 1, dir = "neutral", page = "B2",
      noteUnit = "share of upper secondary vocational students",
      flow = "vet_share",
      filters = list(EDUCATION_LEV = "ISCED11_35SW", SEX = "_T"))
  )

  # Values are selected from published observations, without calculated summaries.
  analyse <- function(rows, ind, co, cc) {
    latest <- latest_by_area(rows)
    list(v = lba_value(latest, co), year = lba_year(latest, co),
      v2 = if (!is.null(cc)) lba_value(latest, cc) else NA_real_,
      year2 = if (!is.null(cc)) lba_year(latest, cc) else NA_character_,
      oecd = lba_value(latest, "OECD"), oecd_year = lba_year(latest, "OECD"),
      spark = by_year(rows, co), spark2 = if (!is.null(cc)) by_year(rows, cc) else NULL)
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
    all_years <- as.numeric(c(spark$years, if (!is.null(vs2)) spark2$years))
    first_year <- min(all_years); year_span <- max(1, max(all_years) - first_year)
    line_pts <- function(values, years) {
      paste(vapply(seq_along(values), function(i) {
        x <- round((as.numeric(years[i]) - first_year) / year_span * W, 2)
        y <- round(H - 3 - ((values[i] - mn) / rng) * (H - 6), 2)
        paste0(x, ",", y)
      }, character(1)), collapse = " ")
    }
    pts <- line_pts(vs, spark$years)
    last_xy <- strsplit(tail(strsplit(pts, " ")[[1]], 1), ",")[[1]]
    lx <- last_xy[1]; ly <- last_xy[2]
    second <- if (!is.null(vs2))
      sprintf('<polyline points="%s" fill="none" stroke="#00877A" stroke-width="1.5" opacity="0.85"/>', line_pts(vs2, spark2$years))
    else ""
    sprintf(
      '<svg class="pf-spark" width="%d" height="%d" viewBox="0 0 %d %d">%s<polyline points="%s" fill="none" stroke="#E87722" stroke-width="1.5"/><circle cx="%s" cy="%s" r="2.4" fill="#E87722"/></svg>',
      W, H, W, H, second, pts, lx, ly)
  }

  card <- function(ind, a, co, cc) {
    unit <- if (ind$unit == "USD") "" else ind$unit
    fmt_val <- function(v) {
      if (is.na(v)) return("—")
      if (ind$unit == "USD") fmt(v, ind$dec) else paste0(fmt(v, ind$dec), if (nzchar(unit)) paste0(" ", unit) else "")
    }
    dated_value <- function(v, year) paste0(fmt_val(v),
      if (!is.na(year)) sprintf(' <span class="pf-year">(%s)</span>', year) else "")

    value_block <- if (!is.null(cc)) {
      sprintf(
        '<div class="pf-duel">
          <div class="pf-duelrow pf-duel-a">
            <span class="pf-duelname">%s</span>
            <span class="pf-val pf-val-a">%s</span>
          </div>
          <div class="pf-duelrow pf-duel-b">
            <span class="pf-duelname">%s</span>
            <span class="pf-val pf-val-b">%s</span>
          </div>
        </div>',
        area_label(co), dated_value(a$v, a$year),
        area_label(cc), dated_value(a$v2, a$year2))
    } else {
      sprintf(
        '<div class="pf-valrow">
          <span class="pf-val">%s</span>
          %s
        </div>',
        fmt_val(a$v), if (!is.na(a$year)) sprintf('<span class="pf-year">%s</span>', a$year) else "")
    }

    sprintf(
      '<a class="pf-card" data-page="%s" href="?page=%s" onclick="eagGoPage(\'%s\');return false" aria-label="Open %s indicator">
        <div class="pf-label">%s</div>
        %s
        <div class="pf-comparow">
          %s
        </div>
        <div class="pf-bottomrow">
          %s
        </div>
        %s
      </a>',
      ind$page, ind$page, ind$page, ind$label,
      ind$label,
      value_block,
      if (!is.na(a$oecd)) sprintf('<span class="pf-oecd">OECD %s</span>', dated_value(a$oecd, a$oecd_year)) else "",
      spark_svg(a$spark, a$spark2),
      if (!is.null(ind$noteUnit)) sprintf('<div class="pf-unitnote">%s</div>', ind$noteUnit) else "")
  }

  exec_summary_html <- function(res, co, cc) {
    paste0('<p class="b-exec">Key Education at a Glance indicators for ', area_label(co),
      if (!is.null(cc)) paste0(" and ", area_label(cc)) else "",
      ', with the OECD average. Each value is shown with its reference year.</p>')
  }

  report_card_html <- function(res, co, cc) {
    dated <- function(v, year, ind) if (is.na(v)) "—" else paste0(
      fmt(v, ind$dec), if (nzchar(ind$unit)) paste0(" ", ind$unit) else "",
      " (", year, ")")
    rows <- vapply(res, function(r) paste0('<tr><td>', r$ind$label, '</td><td>',
      dated(r$a$v, r$a$year, r$ind), '</td>',
      if (!is.null(cc)) paste0('<td>', dated(r$a$v2, r$a$year2, r$ind), '</td>') else "",
      '<td>', dated(r$a$oecd, r$a$oecd_year, r$ind), '</td></tr>'), character(1))
    paste0('<table class="published-values"><thead><tr><th>Indicator</th><th>', area_label(co),
      '</th>', if (!is.null(cc)) paste0('<th>', area_label(cc), '</th>') else "",
      '<th>Published OECD average</th></tr></thead><tbody>',
      paste(rows, collapse = ""), '</tbody></table>')
  }

  # Self-contained HTML country brief (system fonts, no external dependencies):
  # header + summary + table of values + indicator cards, styled with an inlined
  # subset of the app's .pf-* CSS. Card onclick handlers are stripped — the brief
  # is a document, not an app.
  brief_html <- function(res, co, cc) {
    cards <- paste0(vapply(res, function(r) card(r$ind, r$a, co, cc), character(1)), collapse = "")
    exec <- exec_summary_html(res, co, cc)
    rcard <- report_card_html(res, co, cc)
    body <- paste0(
      '<header><div class="b-date">', format(Sys.Date(), "%d %B %Y"), '</div>',
      '<div class="b-pub">Education at a Glance — Country Brief</div><h1>',
      area_label(co), if (!is.null(cc)) paste0(" <span class='b-vs'>compared with</span> ", area_label(cc)), '</h1></header>',
      if (nzchar(exec)) paste0('<h2>Summary</h2>', exec),
      if (nzchar(rcard)) paste0('<h2>Indicator values</h2>', rcard),
      '<h2>Headline indicators</h2><div class="pf-grid">', cards, '</div>',
      '<footer>Generated ', format(Sys.Date(), "%d %B %Y"),
      ' · Source: OECD, <em>Education at a Glance</em>, OECD Data Explorer · © OECD ',
      format(Sys.Date(), "%Y"), '</footer>')
    body <- gsub(' onclick="[^"]*"', '', body)
    paste0('<!DOCTYPE html><html lang="en"><head><meta charset="utf-8">',
      '<title>EAG Country Brief — ', area_label(co), '</title>',
      '<style>
        *{box-sizing:border-box}\n        .published-values{margin:0 16px;border-collapse:collapse;font-size:12px}\n        .published-values th,.published-values td{padding:6px;border-bottom:1px solid #E1E5EA;text-align:left}
        body{font-family:system-ui,-apple-system,"Segoe UI",sans-serif;color:#1A2733;margin:0 auto;padding:0 0 40px;background:#fff;max-width:1000px}
        header{background:#003865;color:#fff;padding:22px 26px;margin:0 0 24px;border-radius:8px;position:relative}
        .b-date{position:absolute;top:24px;right:26px;font-size:11px;opacity:.7}
        .b-pub{font-size:12px;font-weight:700;text-transform:uppercase;letter-spacing:.08em;opacity:.75;margin-bottom:6px}
        h1{margin:0;font-size:28px} .b-vs{font-weight:400;font-size:17px;opacity:.75}
        h2{font-size:15px;color:#003865;text-transform:uppercase;letter-spacing:.06em;margin:26px 16px 12px}
        .pf-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(230px,1fr));gap:14px;margin:0 16px}
        .pf-grid>.pf-card{min-width:0}
        .pf-card{border:1px solid #E1E5EA;border-radius:6px;padding:12px 14px 10px;display:flex;flex-direction:column;gap:4px;break-inside:avoid;color:inherit;text-decoration:none}
        .pf-label{font-size:11.5px;font-weight:700;color:#6D6E71;text-transform:uppercase;letter-spacing:.05em;line-height:1.3}
        .pf-valrow{display:flex;align-items:baseline;gap:8px;flex-wrap:wrap}
        .pf-val{font-size:24px;font-weight:800;color:#003865;font-variant-numeric:tabular-nums;white-space:nowrap}
        .pf-year{font-size:11px;color:#8493A0}
        .pf-comparow{display:flex;gap:10px;font-size:12px;min-height:16px} .pf-oecd{color:#6D6E71}
        .pf-bottomrow{display:flex;align-items:center;justify-content:space-between;gap:8px;margin-top:2px}
        .pf-rank{font-size:11px;font-weight:700;border-radius:10px;padding:2px 8px;white-space:nowrap;min-width:0;max-width:100%;overflow:hidden;text-overflow:ellipsis}
        .pf-rank-top{background:#E3F2EC;color:#00694A}.pf-rank-mid{background:#EEF1F4;color:#45525E}.pf-rank-bottom{background:#FBEAE5;color:#B7472A}
        .pf-nospark{color:#C6CDD4;font-size:12px} .pf-unitnote{font-size:10.5px;color:#8493A0}
        .pf-duel{display:flex;flex-direction:column;gap:2px}
        .pf-duelrow{display:flex;align-items:baseline;gap:8px;flex-wrap:wrap}
        .pf-duelname{font-size:12px;font-weight:600;min-width:72px;color:#45525E;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
        .pf-duel .pf-val{font-size:19px} .pf-val-a{color:#E87722}.pf-val-b{color:#00877A}
        .pf-golink{color:#0070CC;font-weight:600;font-size:12px;white-space:nowrap}
        .pf-similar{font-size:14px;line-height:1.6;margin:0 16px} .pf-none{color:#6D6E71;font-size:13px;margin:0 16px}
        footer{margin:30px 16px 0;padding-top:14px;border-top:1px solid #E1E5EA;font-size:11.5px;color:#8493A0}
        .b-exec{font-size:14.5px;line-height:1.65;margin:0 16px;max-width:88ch}
        .rc-legend{display:flex;gap:18px;flex-wrap:wrap;margin:0 16px 10px;font-size:11.5px;color:#45525E;align-items:center}
        .rc-legend span{display:inline-flex;align-items:center;gap:5px}
        .rc-grid{margin:0 16px;border:1px solid #E1E5EA;border-radius:6px;padding:6px 14px}
        .rc-row{display:flex;align-items:center;gap:14px;padding:5px 0;border-bottom:1px solid #F0F2F5}
        .rc-row:last-child{border-bottom:none}
        .rc-label{flex:1;font-size:12.5px;color:#45525E;min-width:180px}
        .rc-svg{flex-shrink:0}
        .rc-val{width:90px;text-align:right;font-size:13px;font-weight:700;color:#003865;font-variant-numeric:tabular-nums}
        @page{size:A4;margin:.45in .3in .5in}
        @media print{
          .pf-grid{grid-template-columns:repeat(3,minmax(0,1fr))}

          h2{break-after:avoid} .pf-card,.rc-grid,.b-exec{break-inside:avoid}
          header{-webkit-print-color-adjust:exact;print-color-adjust:exact}
        }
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
            div(class = "panel-note", "Select a card to open the full indicator. Reference years are shown in brackets and may differ between countries; the small line charts show the trend since 2005.")
          ),
          downloadLink("pf_brief", label = HTML("&#8595;&nbsp;Download country brief (PDF)"),
                       class = "eag-dl")
        ),
        div(class = "panel-body",
          shinycssloaders::withSpinner(
            uiOutput("pf_grid"), type = 7, color = "#0070CC", size = 0.7,
            caption = tags$span(class = "spin-cap", "Assembling country profile…"))
        ),
        div(class = "panel-src", paste0("Source: ", SRC))
      )
    )
  }

  server <- function(input, output, session, rv) {

    # Fetch every headline indicator (all countries, from 2005) and analyse it for
    # the current highlight/compare selection. A failed/empty indicator is dropped
    # rather than failing the whole profile (mirrors the JS Promise.allSettled).
    # All indicators are read from one snapshot generation.
    results <- reactive({
      co <- rv$country; cc <- rv$country2
      if (!is_country(co)) return(list())
      with_snapshot_generation(collect_results(co, cc))
    })
    collect_results <- function(co, cc) {
      out <- list()
      for (ind in INDICATORS) {
        rows <- tryCatch(
          if (!is.null(ind$fetch)) ind$fetch()
          else fetch_data(ind$flow, ind$filters, start = "2005"),
          error = function(e) NULL)
        if (!is.null(rows) && nrow(rows)) {
          a <- tryCatch(analyse(rows, ind, co, cc), error = function(e) NULL)
          if (!is.null(a)) out[[length(out) + 1]] <- list(ind = ind, a = a)
        }
      }
      out
    }

    output$pf_title <- renderText({
      co <- rv$country; cc <- rv$country2
      if (!is_country(co)) return("Select a country in the bar above")
      paste0(area_label(co), if (!is.null(cc)) paste0(" — compared with ", area_label(cc)) else "")
    })

    # Show status only while a comparison is active.
    output$pf_head <- renderPanelUI({
      cc <- rv$country2
      if (!is_country(rv$country) || is.null(cc)) return(NULL)
      cls <- paste0("pf-head pf-compare-banner", if (!is.null(cc)) " is-on" else "")
      inner <- if (!is.null(cc)) {
        sprintf(
          '<span class="pf-cmp-dot"></span>Comparing <strong>%s</strong> with <strong>%s</strong> — every card shows both. <button class="pf-cmp-clear" onclick="eagClearCompare()">Clear</button>',
          area_label(rv$country), area_label(cc))
      }
      div(class = cls, HTML(inner))
    })

    output$pf_grid <- renderPanelUI({
      if (!is_country(rv$country))
        return(div(class = "pf-none", "Select a country in the bar above to see its profile."))
      res <- results()
      if (!length(res))
        return(div(class = "pf-none", "No data received — the OECD API may be rate-limiting; retry in a minute."))
      co <- rv$country; cc <- rv$country2
      div(class = "pf-grid",
          HTML(paste0(vapply(res, function(r) card(r$ind, r$a, co, cc), character(1)), collapse = "")))
    })

    # Country brief download: production always returns PDF. The HTML path is available
    # only behind an explicit test option, never as a silent user-facing fallback.
    # (options(eag.brief_html = TRUE) forces the HTML path — used by tests.)
    brief_pdf_ok <- local({
      ok <- NULL
      function() {
        if (isTRUE(getOption("eag.brief_html"))) return(FALSE)
        if (is.null(ok)) ok <<- requireNamespace("chromote", quietly = TRUE) &&
            !is.null(tryCatch(chromote::find_chrome(), error = function(e) NULL))
        ok
      }
    })

    write_utf8 <- function(text, path) {
      # Write already-encoded bytes; a text connection can truncate Unicode when
      # the host's native locale is C (notably headless Windows R sessions).
      if (!validUTF8(text) || identical(Encoding(text), "latin1")) text <- enc2utf8(text)
      writeBin(charToRaw(text), path)
    }

    output$pf_brief <- downloadHandler(
      filename = function() {
        paste0("eag-country-brief-", tolower(rv$country),
               if (!is.null(rv$country2)) paste0("-vs-", tolower(rv$country2)),
                if (isTRUE(getOption("eag.brief_html"))) ".html" else ".pdf")
      },
      contentType = if (isTRUE(getOption("eag.brief_html"))) "text/html" else "application/pdf",
      content = function(file) {
        req(is_country(rv$country))
        res <- results()
        html <- brief_html(res, rv$country, rv$country2)
        if (isTRUE(getOption("eag.brief_html"))) return(write_utf8(html, file))
        if (!brief_pdf_ok())
          stop("PDF export is temporarily unavailable because Chromium is not installed on the server")
        cache_dir <- file.path(tempdir(), "eag-country-brief-cache")
        dir.create(cache_dir, showWarnings = FALSE, recursive = TRUE)
        cache_key <- substr(rlang::hash(list(rv$country, rv$country2, res, html)), 1, 24)
        cache_file <- file.path(cache_dir, paste0(cache_key, ".pdf"))
        cache_valid <- file.exists(cache_file) && file.info(cache_file)$size > 30000 &&
          isTRUE(tryCatch(identical(rawToChar(readBin(cache_file, "raw", 4)), "%PDF"),
                          error = function(e) FALSE))
        if (cache_valid) {
          file.copy(cache_file, file, overwrite = TRUE)
          return(invisible())
        }
        tmp <- tempfile(fileext = ".html")
        write_utf8(html, tmp)
        b <- chromote::ChromoteSession$new()
        on.exit(try(b$close(), silent = TRUE), add = TRUE)
        # Register the load listener BEFORE navigating: local file:// pages load faster
        # than a navigate-then-listen sequence, and the missed event then times out.
        p <- b$Page$loadEventFired(wait_ = FALSE)
        b$Page$navigate(paste0("file:///", utils::URLencode(normalizePath(tmp, winslash = "/"), reserved = FALSE)), wait_ = FALSE)
        b$wait_for(p)
        Sys.sleep(0.5)                      # allow SVG/layout painting to settle
        pdf <- b$Page$printToPDF(printBackground = TRUE,
                                 paperWidth = 8.27, paperHeight = 11.69,   # A4
                                 marginTop = 0, marginBottom = 0,          # @page owns margins so
                                 marginLeft = 0, marginRight = 0,          # continuations clear page tops
                                 preferCSSPageSize = TRUE)
        writeBin(jsonlite::base64_dec(pdf$data), file)
        .atomic_replace(cache_file, function(tmp_cache) {
          if (!file.copy(file, tmp_cache, overwrite = TRUE)) stop("Could not cache the generated PDF")
        })
      }
    )
    outputOptions(output, "pf_brief", suspendWhenHidden = FALSE)
  }

  PAGES[["profile"]] <<- list(
    title = "Country profile",
    subtitle = tagList("Where ", hl_name("the selected country"),
      " stands on the headline indicators of Education at a Glance, compared with the OECD average.",
      " Choose a second country in the bar above to compare the two side by side, or download the profile as a PDF brief."),
    ui = ui, server = server,
    snapshot_fetch = function() {
      for (ind in INDICATORS) {
        if (!is.null(ind$fetch)) ind$fetch()
        else fetch_data(ind$flow, ind$filters, start = "2005")
      }
    }
  )
})
