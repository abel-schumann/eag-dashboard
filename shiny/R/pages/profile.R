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
    list(id = "premium", label = "Relative earnings, tertiary",
      unit = "", dec = 0, dir = "high", page = "A4",
      noteUnit = "index, upper secondary = 100 (includes post-secondary non-tertiary in Colombia, France, Italy, Peru and Switzerland)",
      flow = "earn_rel",
      filters = list(SEX = "_T", AGE = "Y25T64", ATTAINMENT_LEV = "ISCED11A_5T8", WORK_TIME_ARNGMNT = "_T"),
      sentence = function(v, c) paste0("tertiary graduates earn ", v, " for every 100 earned by upper-secondary workers")),
    list(id = "spend", label = "Spending per student",
      unit = "USD", dec = 0, dir = "neutral", page = "C1",
      noteUnit = "USD PPP per full-time-equivalent student, primary to tertiary",
      flow = "exp_per_student",
      filters = list(EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU",
                     EXPENDITURE_TYPE = "DIR_EXP", PRICE_BASE = "V", UNIT_MEASURE = "USD_PPP_ST"),
      sentence = function(v, c) paste0(c, " spends ", v, " per full-time-equivalent student per year (USD, purchasing-power adjusted)")),
    list(id = "gdp", label = "Education spending, share of GDP",
      unit = "%", dec = 2, dir = "neutral", page = "C1",
      flow = "exp_gdp",
      filters = list(EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = "_T", EXP_DESTINATION = "INST_EDU"),
      sentence = function(v, c) paste0(v, " of GDP goes to primary-to-tertiary education")),
    list(id = "pub", label = "Government share of funding",
      unit = "%", dec = 1, dir = "neutral", page = "C3",
      noteUnit = "primary to tertiary, institutional funding after transfers",
      flow = "fund_source",
      filters = list(EDUCATION_LEV = "ISCED11_1T8", EXP_SOURCE = "S13", EXP_DESTINATION = "INST_EDU",
                     UNIT_MEASURE = "PT_EXP", PRICE_BASE = "_Z", Q_SHEET = "_Z"),
      sentence = function(v, c) paste0(v, " of primary-to-tertiary institutional funding comes from government, after transfers")),
    list(id = "sal", label = "Teacher salary (actual, lower secondary)",
      unit = "USD", dec = 0, dir = "high", page = "D3",
      noteUnit = "USD PPP, full-time teachers aged 25–64, lower secondary (general), public institutions",
      flow = "sal_actual",
      filters = list(UNIT_MEASURE = "USD_PPP", EDUCATION_LEV = "ISCED11_24", AGE = "Y25T64", SEX = "_T"),
      sentence = function(v, c) paste0("full-time lower-secondary (general) teachers earn ", v, " per year (USD, purchasing-power adjusted)")),
    list(id = "salrel", label = "Statutory teacher pay vs other graduates",
      unit = "", dec = 2, dir = "high", page = "D3",
      noteUnit = "lower secondary (general), typical qualification, 15 yrs experience; ratio vs full-time, full-year tertiary-educated workers",
      flow = "sal_sta_rel",
      filters = list(MEASURE = "SAL_STA_REL_TER", UNIT_MEASURE = "FCTR_EARN_FT_TER",
                     EDUCATION_LEV = "ISCED11_24", PERS_QUAL_LEV = "TYP_EXP", PERS_EXP_LEV = "EXP15"),
      sentence = function(v, c) paste0("statutory pay for lower-secondary (general) teachers with typical qualifications and 15 years of experience is ", v, "× the earnings of full-time, full-year tertiary-educated workers")),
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
      sentence = function(v, c) paste0(v, " of bachelor’s students are internationally mobile (includes citizens returning from study abroad)")),
    list(id = "vet", label = "VET share, upper secondary",
      unit = "%", dec = 1, dir = "neutral", page = "B2",
      noteUnit = "% of upper-secondary students in vocational programmes",
      # Derived: ENRL(vocational upper-sec) / ENRL(upper-sec), joined by area+year so
      # ranks and sparklines work (no ready-made within-level VET-share flow exists).
      fetch = function() {
        rows <- fetch_data("enrol_counts",
          list(EDUCATION_LEV = c("ISCED11_35", "ISCED11_3"), MEASURE = "ENRL",
               MOBILITY = "_T", SEX = "_T"), start = "2005")
        rows$.v <- val_col(rows)
        voc <- rows[rows$EDUCATION_LEV == "ISCED11_35" & !is.na(rows$.v),
                    c("REF_AREA", "TIME_PERIOD", ".v")]
        tot <- rows[rows$EDUCATION_LEV == "ISCED11_3" & !is.na(rows$.v),
                    c("REF_AREA", "TIME_PERIOD", ".v")]
        names(voc)[3] <- "n_voc"; names(tot)[3] <- "n_tot"
        m <- merge(voc, tot, by = c("REF_AREA", "TIME_PERIOD"))
        if (anyDuplicated(voc[c("REF_AREA", "TIME_PERIOD")]) || anyDuplicated(tot[c("REF_AREA", "TIME_PERIOD")]))
          stop("VET profile contains duplicate area-year observations.")
        m <- m[m$n_tot > 0 & m$n_voc >= 0 & m$n_voc <= m$n_tot, , drop = FALSE]
        data.frame(REF_AREA = m$REF_AREA, TIME_PERIOD = m$TIME_PERIOD,
                   OBS_VALUE = m$n_voc / m$n_tot * 100, stringsAsFactors = FALSE)
      },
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
      oecd_year = lba_year(latest, "OECD"),
      n = n, rank = rank_of(v), rank2 = rank_of(v2), mean = mean_v, sd = sd_v, z = z,
      vmin = if (n > 0) min(values) else NA_real_,
      vmax = if (n > 0) max(values) else NA_real_,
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
    dated_value <- function(v, year) paste0(fmt_val(v),
      if (!is.na(year)) sprintf(' <span class="pf-year">(%s)</span>', year) else "")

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
        area_label(co), dated_value(a$v, a$year), rank_chip(a$rank, a$n, ind),
        area_label(cc), dated_value(a$v2, a$year2), rank_chip(a$rank2, a$n, ind))
    } else {
      sprintf(
        '<div class="pf-valrow">
          <span class="pf-val">%s</span>
          %s
        </div>',
        fmt_val(a$v), if (!is.na(a$year)) sprintf('<span class="pf-year">%s</span>', a$year) else "")
    }

    sprintf(
      '<a class="pf-card" data-page="%s" href="#/%s" onclick="eagGoPage(\'%s\');return false" aria-label="Open %s indicator">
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
      </a>',
      ind$page, ind$page, ind$page, ind$label,
      ind$label,
      value_block,
      if (!is.na(a$oecd)) sprintf('<span class="pf-oecd">OECD %s</span>', dated_value(a$oecd, a$oecd_year)) else "",
      "",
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
      # a$mean is an unweighted mean over reporting countries in mixed years; prefer the
      # genuinely fetched OECD aggregate and only call it "the OECD average" when it exists.
      ref     <- if (!is.na(a$oecd)) a$oecd else a$mean
      ref_lab <- if (!is.na(a$oecd)) "the OECD average" else "the cross-country average"
      above <- a$v > ref
      strength <- if (abs(a$z) > 1.6) "far " else if (abs(a$z) > 0.9) "well " else "somewhat "
      dir_word <- if (above) "above" else "below"
      v_txt <- if (ind$unit == "USD") paste0(fmt(a$v, ind$dec), " USD")
               else paste0(fmt(a$v, ind$dec), if (nzchar(ind$unit)) paste0(" ", ind$unit) else "")
      sprintf(
        '<li onclick="eagGoPage(\'%s\')"><strong>%s</strong> — %s, %s%s %s of %s%s <span class="pf-golink">%s →</span></li>',
        ind$page, ind$label, ind$sentence(v_txt, c_lab), strength, dir_word,
        ref_lab, fmt(ref, ind$dec), if (ind$unit == "%") " %" else "", ind$page)
    }, character(1))
    # Keep list semantics while making the whole finding a native keyboard-operable link.
    lis <- gsub(
      "<li onclick=\"eagGoPage\\('([^']+)'\\)\">",
      "<li><a class=\"pf-standout-link\" href=\"#/\\1\" onclick=\"eagGoPage('\\1');return false\">",
      lis)
    lis <- sub("</li>$", "</a></li>", lis)
    paste0('<ul class="pf-standout">', paste(lis, collapse = ""), '</ul>')
  }

  # Nearest neighbours on the standardized indicator profile: codes of the 3 closest
  # systems (character(0) when too little overlapping data). Shared by the peers panel,
  # the brief's executive summary, and similar_html.
  closest_peers <- function(results, co) {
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
    if (length(dists) < 3) return(character(0))
    top <- dists[order(vapply(dists, function(x) x$d, numeric(1)))][1:3]
    vapply(top, function(t) t$c, character(1))
  }

  similar_html <- function(results, co) {
    peers <- closest_peers(results, co)
    if (!length(peers)) return('<p class="pf-none">Not enough overlapping data.</p>')
    names_html <- vapply(peers, function(c) paste0("<strong>", area_label(c), "</strong>"), character(1))
    joined <- if (length(names_html) > 1) {
      paste0(paste(names_html[-length(names_html)], collapse = ", "), " and ", names_html[length(names_html)])
    } else names_html[1]
    sprintf(
      '<p class="pf-similar">Across these headline indicators, the education systems most similar to <strong>%s</strong> are %s.</p>',
      area_label(co), joined)
  }

  # ── brief building blocks ──

  # Executive summary: controlled-template prose (no free generation) synthesizing
  # quartile counts, the strongest above/below-OECD standouts, the compare scorecard,
  # and the nearest-neighbour systems.
  exec_summary_html <- function(res, co, cc) {
    c_lab <- area_label(co)
    ranked <- Filter(function(r) !is.na(r$a$rank) && r$a$n >= 15, res)
    n_ind <- length(ranked)
    if (n_ind < 5) return("")
    top_q <- sum(vapply(ranked, function(r) r$a$rank <= ceiling(r$a$n / 4), logical(1)))
    bot_q <- sum(vapply(ranked, function(r) r$a$rank > r$a$n - ceiling(r$a$n / 4), logical(1)))
    sentences <- sprintf(
      "Across the %d headline indicators of <em>Education at a Glance</em> where %s reports comparable data, it places in the top quarter of reporting countries on %d and in the bottom quarter on %d.",
      n_ind, c_lab, top_q, bot_q)

    scored <- Filter(function(r) !is.na(r$a$z), ranked)
    if (length(scored)) {
      above <- Filter(function(r) r$a$z > 0, scored)
      below <- Filter(function(r) r$a$z < 0, scored)
      pick <- function(xs) if (length(xs)) xs[[order(-abs(vapply(xs, function(r) r$a$z, numeric(1))))[1]]] else NULL
      hi <- pick(above); lo <- pick(below)
      v_txt <- function(r) if (r$ind$unit == "USD") paste0(fmt(r$a$v, r$ind$dec), " USD")
        else paste0(fmt(r$a$v, r$ind$dec), if (nzchar(r$ind$unit)) paste0(" ", r$ind$unit) else "")
      if (!is.null(hi)) sentences <- c(sentences, sprintf(
        "Its most distinctive result on the high side is <strong>%s</strong>: %s, %s the cross-country average.",
        tolower(hi$ind$label), hi$ind$sentence(v_txt(hi), c_lab),
        if (abs(hi$a$z) > 1.6) "far above" else "well above"))
      if (!is.null(lo)) sentences <- c(sentences, sprintf(
        "The clearest outlier in the other direction is <strong>%s</strong>: %s, %s the cross-country average.",
        tolower(lo$ind$label), lo$ind$sentence(v_txt(lo), c_lab),
        if (abs(lo$a$z) > 1.6) "far below" else "below"))
    }

    if (!is.null(cc)) {
      duels <- Filter(function(r) r$ind$dir != "neutral" && !is.na(r$a$v) && !is.na(r$a$v2), res)
      if (length(duels) >= 4) {
        lead <- sum(vapply(duels, function(r)
          if (r$ind$dir == "low") r$a$v < r$a$v2 else r$a$v > r$a$v2, logical(1)))
        sentences <- c(sentences, sprintf(
          "Compared directly with %s, %s shows the stronger result on %d of the %d indicators where both report data and a direction can be read (latest observations may differ in year).",
          area_label(cc), c_lab, lead, length(duels)))
      }
    }

    peers <- closest_peers(res, co)
    if (length(peers)) {
      pn <- vapply(peers, area_label, character(1))
      sentences <- c(sentences, sprintf(
        "Overall, the education systems most similar to %s on this profile are %s, %s and %s.",
        c_lab, pn[1], pn[2], pn[3]))
    }
    paste0('<p class="b-exec">', paste(sentences, collapse = " "), "</p>")
  }

  # Report card: one row per indicator — the cross-country min→max range as a track, the
  # cross-country mean as a tick, the country (orange) and compare country (teal) as dots. Position
  # within the distribution is readable at a glance; pure inline SVG.
  report_card_html <- function(res, co, cc) {
    W <- 260; H <- 20
    rows <- vapply(res, function(r) {
      a <- r$a
      if (is.na(a$vmin) || is.na(a$vmax) || a$n < 15) return("")
      rng <- a$vmax - a$vmin; if (rng == 0) return("")
      px <- function(x) round(6 + (x - a$vmin) / rng * (W - 12), 1)
      dot <- function(v, col) if (is.na(v)) "" else
        sprintf('<circle cx="%s" cy="%d" r="5" fill="%s"/>', px(v), H / 2, col)
      tick <- if (is.na(a$mean)) "" else sprintf(
        '<line x1="%s" y1="3" x2="%s" y2="%d" stroke="#003865" stroke-width="2"/>',
        px(a$mean), px(a$mean), H - 3)
      svg <- sprintf(
        '<svg class="rc-svg" width="%d" height="%d" viewBox="0 0 %d %d"><line x1="6" y1="%d" x2="%d" y2="%d" stroke="#E1E5EA" stroke-width="4" stroke-linecap="round"/>%s%s%s</svg>',
        W, H, W, H, H / 2, W - 6, H / 2, tick, dot(a$v2, "#00877A"), dot(a$v, "#E87722"))
      val_txt <- if (r$ind$unit == "USD") fmt(a$v, r$ind$dec)
        else paste0(fmt(a$v, r$ind$dec), if (nzchar(r$ind$unit)) paste0(" ", r$ind$unit) else "")
      sprintf('<div class="rc-row"><span class="rc-label">%s</span>%s<span class="rc-val">%s</span></div>',
              r$ind$label, svg, val_txt)
    }, character(1))
    rows <- rows[nzchar(rows)]
    if (!length(rows)) return("")
    legend <- paste0(
      '<div class="rc-legend"><span><svg width="14" height="10"><circle cx="7" cy="5" r="5" fill="#E87722"/></svg> ',
      area_label(co), "</span>",
      if (!is.null(cc)) paste0('<span><svg width="14" height="10"><circle cx="7" cy="5" r="5" fill="#00877A"/></svg> ',
                               area_label(cc), "</span>"),
      '<span><svg width="14" height="10"><line x1="7" y1="0" x2="7" y2="10" stroke="#003865" stroke-width="2"/></svg> Cross-country average</span>',
      '<span><svg width="30" height="10"><line x1="2" y1="5" x2="28" y2="5" stroke="#E1E5EA" stroke-width="4" stroke-linecap="round"/></svg> Range across countries (min–max)</span></div>')
    paste0(legend, '<div class="rc-grid">', paste(rows, collapse = ""), "</div>")
  }

  # Self-contained HTML country brief (system fonts, no external dependencies):
  # header + executive summary + report card + indicator cards + narrative
  # + peers, styled with an inlined subset of the app's .pf-* CSS. Card onclick
  # handlers are stripped — the brief is a document, not an app.
  brief_html <- function(res, co, cc) {
    cards <- paste0(vapply(res, function(r) card(r$ind, r$a, co, cc), character(1)), collapse = "")
    exec <- exec_summary_html(res, co, cc)
    rcard <- report_card_html(res, co, cc)
    body <- paste0(
      '<header><div class="b-date">', format(Sys.Date(), "%d %B %Y"), '</div>',
      '<div class="b-pub">Education at a Glance — Country Brief</div><h1>',
      area_label(co), if (!is.null(cc)) paste0(" <span class='b-vs'>compared with</span> ", area_label(cc)), '</h1></header>',
      if (nzchar(exec)) paste0('<h2>Executive summary</h2>', exec),
      if (nzchar(rcard)) paste0('<h2>Report card — position within the reporting-country range</h2>', rcard),
      '<h2>Headline indicators</h2><div class="pf-grid">', cards, '</div>',
      '<div class="b-final"><h2>What stands out</h2>', standout_html(res, co),
      '<h2>Closest education systems</h2>', similar_html(res, co),
      '<footer>Generated ', format(Sys.Date(), "%d %B %Y"),
      ' · Data: OECD Data Explorer (SDMX API, agency OECD.EDU.IMEP) · Unofficial companion to the annual <em>Education at a Glance</em>.</footer>')
    body <- paste0(body, "</div>")
    body <- gsub(' onclick="[^"]*"', '', body)
    paste0('<!DOCTYPE html><html lang="en"><head><meta charset="utf-8">',
      '<title>EAG Country Brief — ', area_label(co), '</title>',
      '<style>
        *{box-sizing:border-box}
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
        .pf-rank{font-size:11px;font-weight:700;border-radius:10px;padding:2px 8px;white-space:nowrap}
        .pf-rank-top{background:#E3F2EC;color:#00694A}.pf-rank-mid{background:#EEF1F4;color:#45525E}.pf-rank-bottom{background:#FBEAE5;color:#B7472A}
        .pf-nospark{color:#C6CDD4;font-size:12px} .pf-unitnote{font-size:10.5px;color:#8493A0}
        .pf-duel{display:flex;flex-direction:column;gap:2px}
        .pf-duelrow{display:flex;align-items:baseline;gap:8px;flex-wrap:wrap}
        .pf-duelname{font-size:12px;font-weight:600;min-width:72px;color:#45525E;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
        .pf-duel .pf-val{font-size:19px} .pf-val-a{color:#E87722}.pf-val-b{color:#00877A}
        .pf-standout{margin:0 16px;padding-left:18px} .pf-standout li{font-size:13.5px;line-height:1.55;margin-bottom:10px}
        .pf-standout-link{color:inherit;text-decoration:none}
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
          .b-final{break-before:page}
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
            div(class = "panel-note", "Click a card for the full indicator. Ranks cover all reporting countries, including non-OECD countries, using latest observations (years may differ). Sparklines share a calendar-year axis from 2005.")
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
      ),
      div(class = "panel-grid",
        div(class = "panel",
          div(class = "panel-head",
            div(
              div(class = "panel-kicker", "Narrative"),
              h3(class = "panel-title", "What stands out"),
              div(class = "panel-note", "Distinctive results relative to reporting countries, compared with the published OECD average where available.")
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
      content = function(file) {
        res <- results()
        html <- brief_html(res, rv$country, rv$country2)
        if (isTRUE(getOption("eag.brief_html"))) return(write_utf8(html, file))
        if (!brief_pdf_ok())
          stop("PDF export is temporarily unavailable because Chromium is not installed on the server")
        cache_dir <- file.path(tempdir(), "eag-country-brief-cache")
        dir.create(cache_dir, showWarnings = FALSE, recursive = TRUE)
        cache_key <- substr(rlang::hash(list(rv$country, rv$country2, res)), 1, 24)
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
        b$Page$navigate(paste0("file:///", gsub("\\\\", "/", tmp)), wait_ = FALSE)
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
  }

  PAGES[["profile"]] <<- list(
    title = "Country Profile",
    subtitle = paste("An automated country note: where the highlight country stands on the headline",
      "indicators of Education at a Glance — values, OECD comparison, rank and trend —",
      "with the most striking findings summarised in plain language."),
    ui = ui, server = server,
    snapshot_fetch = function() {
      for (ind in INDICATORS) {
        if (!is.null(ind$fetch)) ind$fetch()
        else fetch_data(ind$flow, ind$filters, start = "2005")
      }
    }
  )
})
