# R/ui_helpers.R — UI building blocks (panels, toggles, sidebar, page chrome) and the
# reactive render helpers that page modules use. Mirrors js/ui.js structure.

# A selectable country: plain ISO-3, excluding averages and subnational entities.
is_country <- function(c) {
  !is.null(c) && length(c) == 1L && !is.na(c) && nzchar(c) &&
    grepl("^[A-Z]{3}$", c) && !(c %in% AVG_CODES) && !(c %in% SUBNAT_CODES) && c != "RUS"
}

# Inline placeholders for the selected countries' names, filled in by app.js
# (eagFillCountryNames) so page text names the country instead of "the highlight country".
hl_name <- function(fallback = "the selected country")
  span(class = "eag-hl", `data-fallback` = fallback, fallback, .noWS = "outside")
cmp_name <- function(fallback = "the comparison country")
  span(class = "eag-cmp", `data-fallback` = fallback, fallback, .noWS = "outside")
# ", Austria" / " and Austria" when a comparison country is selected, otherwise nothing.
cmp_list <- function() span(class = "eag-cmp-list", .noWS = "outside")
cmp_and <- function() span(class = "eag-cmp-and", .noWS = "outside")
# "Germany, Austria and the OECD average" (or "Germany and the OECD average").
countries_and_oecd <- function() tagList(hl_name(), cmp_list(), " and the OECD average")

# External link without stray whitespace before following punctuation.
ext_link <- function(url, ...) tags$a(href = url, target = "_blank", rel = "noopener", ..., .noWS = "outside")

country_choices <- function() {
  codes <- Filter(is_country, names(AREA_NAMES))
  labs  <- vapply(codes, function(c) AREA_NAMES[[c]], character(1))
  o <- order(labs)
  stats::setNames(codes[o], labs[o])
}

# ── panel: a white card wrapping one chart ───────────────────────
# `controls` is optional UI (e.g. pbtn_group) shown below the title and description.
# The chart is an echarts4rOutput wrapped in a loading spinner; PNG/data export
# live in the chart's own toolbox (top-right on hover). A source line + copy-link
# button sit in the foot, mirroring the JS panel toolbar.
panel <- function(id, title, kicker = NULL, note = NULL, source = NULL,
                  controls = NULL, height = 420) {
  div(class = "panel", `aria-labelledby` = paste0(id, "-title"),
    div(class = "panel-head",
      div(
        if (!is.null(kicker)) div(class = "panel-kicker", kicker),
        h3(class = "panel-title", id = paste0(id, "-title"), title),
        if (!is.null(note)) div(class = "panel-note", note)
      ),
      controls
    ),
    div(class = "panel-body", role = "region", `aria-label` = if (is.character(title)) paste("Chart:", title) else "Chart",
      shinycssloaders::withSpinner(
        echarts4r::echarts4rOutput(id, height = paste0(height, "px")),
        type = 7, color = "#0070CC", size = 0.7,
        caption = tags$span(class = "spin-cap", "Loading OECD data…"))
    ),
    div(class = "panel-foot",
      div(class = "panel-src", id = paste0(id, "-source"),
        if (!is.null(source)) paste0("Source: ", source) else ""),
      div(class = "panel-tools",
        tags$button(type = "button", class = "ptool ptool-info", `data-act` = "info",
                    onclick = sprintf("Shiny.setInputValue('provenance_open','%s',{priority:'event'})", id),
                    `aria-haspopup` = "dialog", title = "Source, filters, data flags and raw data for this chart", "ⓘ Source"),
        tags$button(type = "button", class = "ptool", `data-act` = "png",
                    onclick = "eagPanelPng(this)", title = "Download chart as PNG", "PNG"),
        tags$button(type = "button", class = "ptool", `data-act` = "csv",
                    onclick = "eagPanelCsv(this)", title = "Download plotted data as CSV", "CSV"),
        tags$button(type = "button", class = "ptool", `data-act` = "link",
                    onclick = "eagCopyLink(this)", title = "Copy link to this view", "Link"))
    )
  )
}

# ── pbtn_group: segmented toggle buttons wired to a Shiny input ───
# input_id: the Shiny input name pages read (e.g. "a1-age"); choices: list of
# c(value, label); selected: default value. Clicking sets input[[input_id]].
pbtn_group <- function(input_id, choices, selected) {
  group_label <- paste("Chart options:", paste(vapply(choices, `[[`, character(1), 2L), collapse = ", "))
  div(class = "pbtn-group", role = "group", `aria-label` = group_label,
    lapply(choices, function(ch) {
      val <- ch[[1]]; lab <- ch[[2]]
      tags$button(
        type = "button",
        class = paste("pbtn", if (identical(val, selected)) "active" else ""),
        `data-input` = input_id, `data-value` = val,
        `aria-pressed` = if (identical(val, selected)) "true" else "false",
        onclick = "eagToggle(this)", lab)
    })
  )
}

# Output ids and toggle values per panel of a rendered page. Every chart has its own
# buttons, so a panel's outputs depend only on the toggles inside it: the snapshot
# builder and the published-value audit enumerate combinations panel by panel instead
# of across the whole page. Content before the first panel (e.g. overview stat cards)
# forms its own unit.
panel_units <- function(html, id_pattern = 'id="(ch_[a-z0-9_]+|pf_grid|st_[a-z0-9_]+)"') {
  chunks <- strsplit(html, '<div class="panel[ "]')[[1]]
  pair_re <- 'data-input="[^"]+" data-value="[^"]+"'
  units <- lapply(chunks, function(x) {
    pairs <- regmatches(x, gregexpr(pair_re, x))[[1]]
    ids <- regmatches(x, gregexpr(id_pattern, x))[[1]]
    list(outputs = unique(sub('^id="([^"]+)"$', "\\1", ids)),
         toggles = split(sub('.*data-value="([^"]+)".*', "\\1", pairs),
                         sub('.*data-input="([^"]+)".*', "\\1", pairs)))
  })
  Filter(function(u) length(u$outputs) > 0, units)
}

# ── stat card (overview hero numbers) ────────────────────────────
stat_card <- function(id, kicker, sub, color, page) {
  tags$a(class = "stat-card stat-link", style = paste0("--ch-color:", color),
      href = paste0("?page=", page), `data-page` = page,
      onclick = sprintf("eagGoPage('%s', event); return false;", page),
      `aria-label` = paste(kicker, sub), title = "Open the full indicator page",
    div(class = "stat-kicker", kicker),
    div(class = "stat-val", uiOutput(id, inline = TRUE)),
    div(class = "stat-sub", sub)
  )
}

# ── page header (breadcrumb + title + subtitle) ──────────────────
page_header <- function(id, pg) {
  ch <- chapter_of(id)
  crumb <- if (!is.null(ch)) ch$label else "Education at a Glance"
  col <- page_color(id)
  div(class = "page-hdr", style = paste0("--ch-color:", col),
    div(class = "ph-crumb", crumb),
    h1(class = "ph-title", pg$title),
    if (!is.null(pg$subtitle)) p(class = "ph-sub", pg$subtitle)
  )
}

# Ordered flat page list (overview first, then chapters) for prev/next footer links.
flat_pages <- function() {
  out <- list(list(id = "overview", title = "Overview"))
  for (ch in NAV) for (pg in ch$pages) out[[length(out) + 1]] <- pg
  out
}

foot_nav <- function(id) {
  flat <- flat_pages()
  i <- which(vapply(flat, function(p) p$id, character(1)) == id)
  if (!length(i)) return(NULL)
  mk <- function(p, cls) {
    if (is.null(p)) return(div(class = "fn-link fn-empty"))
    tags$a(class = paste("fn-link", cls), href = paste0("?page=", p$id), `data-page` = p$id,
      onclick = sprintf("eagGoPage('%s', event); return false;", p$id),
      `aria-label` = paste(if (cls == "fn-prev") "Previous page:" else "Next page:", p$title),
      span(class = "fn-dir", if (cls == "fn-prev") "← Previous" else "Next →"),
      span(class = "fn-title", p$title))
  }
  prev <- if (i > 1) flat[[i - 1]] else NULL
  nxt  <- if (i < length(flat)) flat[[i + 1]] else NULL
  div(class = "page-footnav", mk(prev, "fn-prev"), mk(nxt, "fn-next"))
}

# ── sidebar navigation (search + overview/profile + chapter groups) ──
# Search words for the sidebar filter: each page's title, introduction, chart titles,
# notes and button labels, plus everyday synonyms of EAG terms.
NAV_SYNONYMS <- list(
  A1 = "qualification degree diploma education level", A2 = "neet youth young people jobless unemployed inactive",
  A3 = "jobs work employed unemployed labour labor", A4 = "earnings salary salaries wages pay income gender gap",
  B1 = "participation school repeat repeaters repetition", B2 = "vocational vet apprenticeship apprentices work-based",
  B3 = "university college entrants part-time", B4 = "subjects stem women gender major",
  B5 = "international foreign mobile mobility abroad migrants exchange",
  C1 = "expenditure spending money cost invest investment budget gdp", C2 = "expenditure spending money cost funding pre-primary",
  C3 = "expenditure spending money cost funding who pays", C4 = "expenditure spending money cost funding vocational",
  C5 = "expenditure spending money cost funding university fees",
  D1 = "class size pupils ratio", D2 = "teachers women age gender staff",
  D3 = "salary salaries pay wages earnings principals school heads",
  D4 = "hours workload working time", D5 = "hours lessons curriculum subjects timetable",
  D6 = "school year days starting age grades compulsory",
  profile = "country profile brief pdf summary", overview = "home start key figures")
nav_keywords <- function(id) {
  pg <- PAGES[[id]]
  txt <- if (is.null(pg)) "" else tryCatch(paste(pg$title, as.character(pg$subtitle), as.character(pg$ui())),
                                           error = function(e) pg$title %||% "")
  txt <- gsub("<[^>]+>", " ", txt)
  txt <- paste(txt, NAV_SYNONYMS[[id]] %||% "")
  tolower(gsub("\\s+", " ", txt))
}

build_sidebar <- function() {
  page_link <- function(id, class, ...) tags$a(class = class, `data-page` = id, href = paste0("?page=", id),
    `data-keywords` = nav_keywords(id), onclick = sprintf("eagGoPage('%s', event); return false;", id), ...)
  tags$nav(class = "sidebar", id = "nav", `aria-label` = "Dashboard navigation",
    div(class = "nav-search",
      tags$label(class = "sr-only", `for` = "navFilter", "Filter dashboard pages"),
      tags$input(id = "navFilter", type = "search",
                 placeholder = "Find an indicator…", autocomplete = "off",
                 `aria-label` = "Find an indicator",
                 oninput = "eagFilterNav(this.value)"),
      div(id = "navNoResults", class = "nav-noresults", hidden = NA, role = "status",
          "No pages match your search.")),
    page_link("overview", "nav-item nav-overview",
        span(class = "nav-badge", style = "--ch-color:#003865", HTML("&#8962;")), "Overview"),
    page_link("profile", "nav-item nav-overview",
        span(class = "nav-badge", style = "--ch-color:#E87722", HTML("&#9733;")), "Country profile"),
    lapply(NAV, function(ch) {
      div(class = "nav-group", id = paste0("grp-", ch$id),
        tags$button(type = "button", class = "nav-chapter", id = paste0("chapter-", ch$id),
          `data-ch` = ch$id, `aria-expanded` = "false",
          `aria-controls` = paste0("pages-", ch$id), onclick = "eagToggleChapter(this)",
          span(class = "nav-badge", style = paste0("--ch-color:", ch$color), ch$id),
          span(class = "nav-chlabel", ch$label),
          span(class = "nav-arrow", HTML("&#9662;"))),
        div(class = "nav-pages", id = paste0("pages-", ch$id), role = "group",
          `aria-labelledby` = paste0("chapter-", ch$id), `aria-hidden` = "true",
          lapply(ch$pages, function(p) page_link(p$id, "nav-item", p$title)))
      )
    }),
    page_link("about", "nav-item nav-overview nav-about",
        span(class = "nav-badge", style = "--ch-color:#6D6E71", "i"), "About & methodology"),
    div(class = "nav-note",
        ext_link(EAG_URL, "Education at a Glance"), " · ", ext_link(DATA_EXPLORER_URL, "OECD Data Explorer"))
  )
}

# ── reactive render helpers used by page modules ─────────────────
# renderChart({ ... }) — like renderEcharts4r but any error (e.g. an API rate-limit)
# becomes a friendly in-panel message instead of a red stack trace.
# NB: shiny::validate MUST be namespace-qualified — jsonlite (attached after shiny in
# global.R) also exports validate(), which silently RETURNS a logical instead of
# raising, and htmlwidgets then chokes on it ("$ operator is invalid for atomic
# vectors" in every error panel).
renderChart <- function(expr) {
  q <- substitute(expr)
  penv <- parent.frame()
  echarts4r::renderEcharts4r({
    # Collect the fetch_data() calls this render makes, keyed by the output's name,
    # so the panel's "About this data" modal can show exactly what was queried.
    .qcollect$active <- list()
    on.exit({
      out <- tryCatch(shiny::getCurrentOutputInfo()$name, error = function(e) NULL)
      ses <- shiny::getDefaultReactiveDomain()
      if (!is.null(out) && !is.null(ses)) {
        qs <- .qcollect$active
        qs <- qs[!duplicated(vapply(qs, function(x) x$url, character(1)))]
        ses$userData$provenance[[out]] <- qs
        if (length(qs)) ses$sendCustomMessage("panelSources", list(id = out,
          sources = panel_sources(qs)))
      }
      .qcollect$active <- NULL
    }, add = TRUE)
    tryCatch({
      widget <- with_snapshot_generation(eval(q, penv))
      htmlwidgets::onRender(widget,
        "function(el){if(window.eagApplyPanelSources)window.eagApplyPanelSources(el.id);}")
    },
      error = function(e)
        shiny::validate(shiny::need(FALSE, paste0("⚠ ", conditionMessage(e)))))
  })
}

# OECD Data Explorer link for a dataflow, opened on the chart's selection (dq = SDMX
# key, pd = first year) in table view. The Explorer's public data space is
# dsDisseminateFinalDMZ; the former "dsDisseminate" space no longer resolves.
data_explorer_url <- function(id, version, key = NULL, start = NULL) {
  url <- sprintf(
    "https://data-explorer.oecd.org/vis?lc=en&df[ds]=dsDisseminateFinalDMZ&df[id]=%s&df[ag]=%s&df[vs]=%s",
    utils::URLencode(id, reserved = TRUE), AGENCY, version)
  if (!is.null(key) && nzchar(key)) url <- paste0(url, "&dq=", gsub("+", "%2B", key, fixed = TRUE))
  if (!is.null(start) && nzchar(start)) url <- paste0(url, "&pd=", start, "%2C")
  paste0(url, "&to[TIME_PERIOD]=false&vw=tb")
}

# The SDMX key of a recorded query URL (".../data/AGENCY,FLOW,VER/<key>?...").
.query_key <- function(url) sub("[?].*$", "", sub("^.*/data/[^/]+/", "", url))

# Union of several keys of one flow, dimension by dimension (a wildcard stays a wildcard).
merge_keys <- function(keys) {
  parts <- lapply(keys, function(k) strsplit(paste0(k, ".END"), ".", fixed = TRUE)[[1]])
  n <- min(lengths(parts)) - 1L
  paste(vapply(seq_len(n), function(i) {
    codes <- lapply(parts, function(p) p[i])
    if (any(!nzchar(unlist(codes)))) return("")
    paste(unique(unlist(strsplit(unlist(codes), "+", fixed = TRUE))), collapse = "+")
  }, character(1)), collapse = ".")
}

# One source link per dataflow used by a chart, covering all of its selections.
panel_sources <- function(qs) {
  flows <- unique(vapply(qs, function(q) paste(q$id, q$version), character(1)))
  lapply(flows, function(fv) {
    group <- Filter(function(q) identical(paste(q$id, q$version), fv), qs)
    q <- group[[1]]
    list(label = q$name, url = data_explorer_url(q$id, q$version,
      merge_keys(vapply(group, function(g) .query_key(g$url), character(1))),
      min(vapply(group, function(g) as.character(g$start), character(1)))))
  })
}

# renderStat({ ... }) — a text stat card value; errors render an em-dash.
# A trailing " (2024)" reference year is shown in small grey type, as on the profile.
renderStat <- function(expr) {
  q <- substitute(expr)
  penv <- parent.frame()
  renderUI({
    v <- tryCatch({ v <- with_snapshot_generation(eval(q, penv)); if (is.null(v) || is.na(v)) "—" else v },
      error = function(e) "—")
    m <- regmatches(v, regexec("^(.*) \\(([0-9]{4})\\)$", v))[[1]]
    if (length(m) == 3) tagList(m[2], " ", span(class = "stat-year", m[3])) else v
  })
}

# renderPanelUI({ ... }) — arbitrary HTML block (profile cards, narrative).
renderPanelUI <- function(expr) {
  q <- substitute(expr)
  penv <- parent.frame()
  renderUI({
    tryCatch(with_snapshot_generation(eval(q, penv)),
      error = function(e) div(class = "err", paste0("⚠ ", conditionMessage(e))))
  })
}

# ── "About this data" (provenance) modal ─────────────────────────
# Built from the queries recorded for one chart output (see renderChart / fetch_data).

# Human-readable filter lines: "AGE: From 25 to 34 years (Y25T34)".
.prov_filters <- function(q) {
  f <- q$metadata %||% FLOWS[[q$flow]]
  dims <- unlist(f$dims)
  # Decode the actual key: includes defaults and singleton auto-pins, not just
  # caller-supplied filters. Empty components are genuinely unconstrained.
  key <- if (!is.null(q$url)) sub("\\?.*$", "", sub("^.*/data/[^/]+/", "", q$url)) else
    build_key(q$flow, q$filters)
  parts <- strsplit(paste0(key, ".END"), ".", fixed = TRUE)[[1]][seq_along(dims)]
  lapply(dims, function(d) {
    part <- parts[match(d, dims)]
    if (!nzchar(part)) return(tags$li(tags$b(d), ": All available codes (wildcard)"))
    codes <- strsplit(part, "+", fixed = TRUE)[[1]]
    labs <- vapply(codes, function(cc) {
      l <- f$codes[[d]][[cc]]
      if (is.null(l)) cc else sprintf("%s (%s)", l, cc)
    }, character(1))
    tags$li(tags$b(d), ": ", paste(labs, collapse = "  +  "))
  })
}

# Register the query's raw CSV for download; returns a session URL (or NULL — e.g.
# testServer's mock session implements registerDataObj as a no-op).
.prov_raw_url <- function(session, q) {
  # Keep an already-rendered panel's source download bound to its generation.
  path <- if (!is.null(q$snapshot_dir)) file.path(q$snapshot_dir, basename(.snap_path(q$url))) else ""
  body <- tryCatch(if (nzchar(path) && file.exists(path)) readRDS(path)$body else .fetch_csv(q$url),
                   error = function(e) NULL)
  if (is.null(body) || !nzchar(body)) return(NULL)
  fname <- sprintf("oecd-eag-%s-raw.csv", q$flow)
  url <- tryCatch(
    session$registerDataObj(
      paste0("raw", substr(rlang::hash(q$url), 1, 10)), dashboard_csv(body),
      function(data, req) {
        shiny::httpResponse(200, "text/csv; charset=utf-8", data,
          headers = list("Content-Disposition" = paste0('attachment; filename="', fname, '"')))
      }),
    error = function(e) NULL)
  if (is.character(url) && nzchar(url)) url else NULL
}

provenance_ui <- function(qs, session) {
  if (is.null(qs) || !length(qs)) {
    return(p(class = "pf-none",
      "No query details recorded yet — open this after the chart has loaded."))
  }
  blocks <- lapply(qs, function(q) {
    dx <- data_explorer_url(q$id, q$version, .query_key(q$url), q$start)
    raw <- .prov_raw_url(session, q)
    div(class = "prov-block",
      div(class = "prov-flow", q$name),
      div(class = "prov-id", sprintf("Dataset %s, version %s", q$id, q$version)),
      tags$ul(class = "prov-filters", .prov_filters(q)),
      if (!is.null(q$years))
        div(class = "prov-meta", sprintf("Data available for %s–%s", q$years[1], q$years[2])),
      div(class = if (length(q$flags)) "prov-flags has-flags" else "prov-flags",
        if (length(q$flags))
          tagList(tags$b("Data flags: "), paste(q$flags, collapse = "; "))
        else "Data flags: none — all observations are normal values."),
      div(class = "prov-links",
        if (!is.null(raw))
          tags$a(class = "ptool", href = raw, download = NA, "↓ Underlying data (CSV)"),
        tags$a(class = "ptool", href = dx, target = "_blank", rel = "noopener",
               "Open in OECD Data Explorer ↗"))
    )
  })
  tagList(
    blocks,
    p(class = "prov-note",
      "Countries report data for different years, so one chart can combine several reference years; ",
      "each bar's tooltip shows its year. The data are updated weekly from the OECD Data Explorer and ",
      "may differ from the printed Education at a Glance where they have been revised.")
  )
}

# Territorial notices on their own (student mobility page).
territorial_panel <- function() div(class = "panel",
  div(class = "panel-head", h3(class = "panel-title", "Territorial notices")),
  div(class = "panel-body about-body", territorial_notices()))

# Shared source guidance (and territorial notices) for the About page.
methodology_notes <- function(disclaimers = FALSE) {
  link <- function(url, label) ext_link(url, label)
  div(class = "panel", div(class = "panel-head", h3(class = "panel-title", "Methodology and notes")),
    div(class = "panel-body about-body",
      p("This dashboard presents a selection of Education at a Glance data. Further indicators, country notes, definitions and coverage are available from the sources below."),
      tags$ul(
        tags$li(link(DATA_EXPLORER_URL, "OECD Data Explorer"),
          ": each chart's source link opens the dataset with the chart's selection, together with the observation flags and country metadata that identify breaks in series, estimates and data included in another category."),
        tags$li(link(EAG_URL, "Education at a Glance"),
          ": the annual publication, with the indicators' full analysis and notes."),
        tags$li(link("https://www.oecd.org/en/publications/education-at-a-glance-2025-sources-methodologies-and-technical-notes_fcfaf2d1-en.html", "Education at a Glance 2025 Sources, Methodologies and Technical Notes"),
          ": country-specific coverage, sources and methodological explanations.")),
      p("The Source button lists the observation flags attached to a chart's data. For which countries and observations a flag concerns, consult the underlying data and the country notes in the publications."),
      p("Where Belgium and the United Kingdom report by community or nation (for example the Flemish Community of Belgium, or England), these appear separately, labelled with the country name. A Flemish Region and a Flemish Community are different reporting areas and are not combined."),
      if (disclaimers) tagList(h4("Territorial notices"), territorial_notices())
    )
  )
}

territorial_notices <- function() tagList(
  p("This document, as well as any data and map included herein, are without prejudice to the status of or sovereignty over any territory, to the delimitation of international frontiers and boundaries and to the name of any territory, city or area."),
  p("The statistical data for Israel are supplied by and under the responsibility of the relevant Israeli authorities. The use of such data by the OECD is without prejudice to the status of the Golan Heights, East Jerusalem and Israeli settlements in the West Bank under the terms of international law."),
  # The heading and text are one verbatim notice; the class keeps the line break visible.
  p(class = "notice-lines", "Note by the Republic of Türkiye\nThe information in this document with reference to “Cyprus” relates to the southern part of the Island. There is no single authority representing both Turkish and Greek Cypriot people on the Island. Türkiye recognises the Turkish Republic of Northern Cyprus (TRNC). Until a lasting and equitable solution is found within the context of the United Nations, Türkiye shall preserve its position concerning the “Cyprus issue”."),
  p(class = "notice-lines", "Note by all the European Union Member States of the OECD and the European Union\nThe Republic of Cyprus is recognised by all members of the United Nations with the exception of Türkiye. The information in this document relates to the area under the effective control of the Government of the Republic of Cyprus."),
  p("Kosovo*: This designation is without prejudice to positions on status, and is in line with United Nations Security Council Resolution 1244/99 and the Advisory Opinion of the International Court of Justice on Kosovo’s declaration of independence.")
)
