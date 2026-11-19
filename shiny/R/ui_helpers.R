# R/ui_helpers.R — UI building blocks (panels, toggles, sidebar, page chrome) and the
# reactive render helpers that page modules use. Mirrors js/ui.js structure.

# A selectable country: plain ISO-3, excluding averages and subnational entities.
is_country <- function(c) {
  !is.null(c) && length(c) == 1L && !is.na(c) && nzchar(c) &&
    grepl("^[A-Z]{3}$", c) && !(c %in% AVG_CODES) && !(c %in% SUBNAT_CODES) && c != "RUS"
}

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

# ── stat card (overview hero numbers) ────────────────────────────
stat_card <- function(id, kicker, sub, color, page) {
  tags$a(class = "stat-card stat-link", style = paste0("--ch-color:", color),
      href = paste0("#/", page),
      onclick = sprintf("eagGoPage('%s', event); return false;", page),
      `aria-label` = paste(kicker, sub), title = "Open the full indicator page",
    div(class = "stat-kicker", kicker),
    div(class = "stat-val", textOutput(id, inline = TRUE)),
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
    tags$a(class = paste("fn-link", cls), href = paste0("#/", p$id),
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
build_sidebar <- function() {
  tags$nav(class = "sidebar", id = "nav", `aria-label` = "Dashboard navigation",
    div(class = "nav-search",
      tags$label(class = "sr-only", `for` = "navFilter", "Filter dashboard pages"),
      tags$input(id = "navFilter", type = "search",
                 placeholder = "Find an indicator…", autocomplete = "off",
                 `aria-label` = "Find an indicator",
                 oninput = "eagFilterNav(this.value)")),
    tags$a(class = "nav-item nav-overview", `data-page` = "overview", href = "#/overview",
        onclick = "eagGoPage('overview', event); return false;",
        span(class = "nav-badge", style = "--ch-color:#003865", HTML("&#8962;")), "Overview"),
    tags$a(class = "nav-item nav-overview", `data-page` = "profile", href = "#/profile",
        onclick = "eagGoPage('profile', event); return false;",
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
          lapply(ch$pages, function(p)
            tags$a(class = "nav-item", `data-page` = p$id, href = paste0("#/", p$id),
                onclick = sprintf("eagGoPage('%s', event); return false;", p$id),
                p$title)))
      )
    }),
    tags$a(class = "nav-item nav-overview nav-about", `data-page` = "about", href = "#/about",
        onclick = "eagGoPage('about', event); return false;",
        span(class = "nav-badge", style = "--ch-color:#6D6E71", "i"), "About & methodology"),
    div(class = "nav-note",
        "An unofficial companion to Education at a Glance.")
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
          sources = lapply(qs, function(q) list(label = q$name,
            url = data_explorer_url(q$id, q$version)))))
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

data_explorer_url <- function(id, version) sprintf(
  "https://data-explorer.oecd.org/vis?df[ds]=dsDisseminate&df[id]=%s&df[ag]=%s&df[vs]=%s",
  utils::URLencode(id, reserved = TRUE), AGENCY, version)

# renderStat({ ... }) — a text stat card value; errors render an em-dash.
renderStat <- function(expr) {
  q <- substitute(expr)
  penv <- parent.frame()
  renderText({
    tryCatch({ v <- with_snapshot_generation(eval(q, penv)); if (is.null(v) || is.na(v)) "—" else v },
      error = function(e) "—")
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
    dx <- sprintf(
      "https://data-explorer.oecd.org/vis?df[ds]=dsDisseminate&df[id]=%s&df[ag]=%s&df[vs]=%s",
      utils::URLencode(q$id, reserved = TRUE), AGENCY, q$version)
    raw <- .prov_raw_url(session, q)
    div(class = "prov-block",
      div(class = "prov-flow", q$name),
      div(class = "prov-id", sprintf("%s (v%s) · dashboard key: %s", q$id, q$version, q$flow)),
      tags$ul(class = "prov-filters", .prov_filters(q)),
      div(class = "prov-meta",
        sprintf("Years requested: %s–%s · rows returned: %s", q$start, q$end,
                format(q$nrow, big.mark = " ")),
        if (!is.null(q$years))
          sprintf(" · reference years present: %s–%s", q$years[1], q$years[2])),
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
      "Countries report in different years, so one chart can mix reference years — each ",
      "bar's tooltip shows its year. The snapshot is scheduled for weekly refresh from the OECD SDMX API; ",
      "values may differ from the printed Education at a Glance where the OECD has ",
      "revised its data.")
  )
}

# Shared source guidance and territorial notices for About and student mobility.
methodology_notes <- function(disclaimers = FALSE) {
  link <- function(url, label) tags$a(href = url, target = "_blank", rel = "noopener", label)
  div(class = "panel", div(class = "panel-head", h3(class = "panel-title", "Methodology and notes")),
    div(class = "panel-body about-body",
      p("This dashboard presents a selection of Education at a Glance data. Further indicators, notes on individual countries and observations, definitions and coverage are available from the sources below."),
      tags$ul(
        tags$li(link("https://data-explorer.oecd.org", "OECD Data Explorer"),
          ": use each chart's linked dataflow, filters, observation flags and country metadata to identify breaks in series, estimates and data included in another category."),
        tags$li(link("https://www.oecd.org/en/publications/education-at-a-glance_19991487.html", "Education at a Glance — publication editions"),
          ": consult the edition matching the observation, including Education at a Glance 2026 when available."),
        tags$li(link("https://www.oecd.org/en/publications/education-at-a-glance-2025-sources-methodologies-and-technical-notes_fcfaf2d1-en.html", "Education at a Glance 2025 Sources, Methodologies and Technical Notes"),
          ": country-specific coverage, sources and methodological explanations. For the 2026 edition, consult Education at a Glance 2026 Sources, Methodologies and Technical Notes once listed by the OECD.")),
      p("The Source button summarises flags; this summary does not describe every affected observation or which other categories it includes. Use the underlying CSV and the publications' country-specific notes before interpreting an included category or a break in series."),
      p("Subnational labels are taken from each dataset and include the parent country. A Flemish region and a Flemish community describe different reporting areas; they are not combined. Some datasets report only national systems, while others also report communities or regions."),
      if (disclaimers) tagList(h4("Territorial notices"), territorial_notices())
    )
  )
}

territorial_notices <- function() tagList(
  p("This document, as well as any data and map included herein, are without prejudice to the status of or sovereignty over any territory, to the delimitation of international frontiers and boundaries and to the name of any territory, city or area."),
  p("The statistical data for Israel are supplied by and under the responsibility of the relevant Israeli authorities. The use of such data by the OECD is without prejudice to the status of the Golan Heights, East Jerusalem and Israeli settlements in the West Bank under the terms of international law."),
  p("Note by the Republic of Türkiye\nThe information in this document with reference to “Cyprus” relates to the southern part of the Island. There is no single authority representing both Turkish and Greek Cypriot people on the Island. Türkiye recognises the Turkish Republic of Northern Cyprus (TRNC). Until a lasting and equitable solution is found within the context of the United Nations, Türkiye shall preserve its position concerning the “Cyprus issue”."),
  p("Note by all the European Union Member States of the OECD and the European Union\nThe Republic of Cyprus is recognised by all members of the United Nations with the exception of Türkiye. The information in this document relates to the area under the effective control of the Government of the Republic of Cyprus."),
  p("Kosovo*: This designation is without prejudice to positions on status, and is in line with United Nations Security Council Resolution 1244/99 and the Advisory Opinion of the International Court of Justice on Kosovo’s declaration of independence.")
)
