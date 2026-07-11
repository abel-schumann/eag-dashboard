# R/ui_helpers.R — UI building blocks (panels, toggles, sidebar, page chrome) and the
# reactive render helpers that page modules use. Mirrors js/ui.js structure.

# A selectable country: plain ISO-3, excluding averages and subnational entities.
is_country <- function(c) {
  !is.null(c) && length(c) == 1L && !is.na(c) && nzchar(c) &&
    grepl("^[A-Z]{3}$", c) && !(c %in% AVG_CODES)
}

country_choices <- function() {
  codes <- Filter(is_country, names(AREA_NAMES))
  labs  <- vapply(codes, function(c) AREA_NAMES[[c]], character(1))
  o <- order(labs)
  stats::setNames(codes[o], labs[o])
}

# ── panel: a white card wrapping one chart ───────────────────────
# `controls` is optional UI (e.g. pbtn_group) shown top-right of the head.
# The chart is an echarts4rOutput wrapped in a loading spinner; PNG/data export
# live in the chart's own toolbox (top-right on hover). A source line + copy-link
# button sit in the foot, mirroring the JS panel toolbar.
panel <- function(id, title, kicker = NULL, note = NULL, source = NULL,
                  controls = NULL, height = 420) {
  div(class = "panel",
    div(class = "panel-head",
      div(
        if (!is.null(kicker)) div(class = "panel-kicker", kicker),
        h3(class = "panel-title", title),
        if (!is.null(note)) div(class = "panel-note", note)
      ),
      controls
    ),
    div(class = "panel-body",
      shinycssloaders::withSpinner(
        echarts4r::echarts4rOutput(id, height = paste0(height, "px")),
        type = 7, color = "#0070CC", size = 0.7,
        caption = tags$span(class = "spin-cap", "Loading OECD data…"))
    ),
    div(class = "panel-foot",
      div(class = "panel-src", if (!is.null(source)) paste0("Source: ", source) else ""),
      div(class = "panel-tools",
        tags$button(class = "ptool", `data-act` = "csv",
                    onclick = "eagPanelCsv(this)", title = "Download plotted data as CSV", "CSV"),
        tags$button(class = "ptool", `data-act` = "link",
                    onclick = "eagCopyLink(this)", title = "Copy link to this view", "Link"))
    )
  )
}

# ── pbtn_group: segmented toggle buttons wired to a Shiny input ───
# input_id: the Shiny input name pages read (e.g. "a1-age"); choices: list of
# c(value, label); selected: default value. Clicking sets input[[input_id]].
pbtn_group <- function(input_id, choices, selected) {
  div(class = "pbtn-group",
    lapply(choices, function(ch) {
      val <- ch[[1]]; lab <- ch[[2]]
      tags$button(
        class = paste("pbtn", if (identical(val, selected)) "active" else ""),
        `data-input` = input_id, `data-value` = val,
        onclick = "eagToggle(this)", lab)
    })
  )
}

# ── stat card (overview hero numbers) ────────────────────────────
stat_card <- function(id, kicker, sub, color, page) {
  div(class = "stat-card stat-link", style = paste0("--ch-color:", color),
      onclick = sprintf("eagGoPage('%s')", page), title = "Open the full indicator page",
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
    h1(class = "ph-title",
       if (id != "overview" && id != "profile") span(class = "ph-code", id),
       pg$title),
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
    div(class = paste("fn-link", cls), onclick = sprintf("eagGoPage('%s')", p$id),
      span(class = "fn-dir", if (cls == "fn-prev") "← Previous" else "Next →"),
      span(class = "fn-title", paste0(if (p$id != "overview") paste0(p$id, " · ") else "", p$title)))
  }
  prev <- if (i > 1) flat[[i - 1]] else NULL
  nxt  <- if (i < length(flat)) flat[[i + 1]] else NULL
  div(class = "page-footnav", mk(prev, "fn-prev"), mk(nxt, "fn-next"))
}

# ── sidebar navigation (search + overview/profile + chapter groups) ──
build_sidebar <- function() {
  tags$nav(class = "sidebar", id = "nav",
    div(class = "nav-search",
      tags$input(id = "navFilter", type = "search",
                 placeholder = "Find an indicator…", autocomplete = "off",
                 oninput = "eagFilterNav(this.value)")),
    div(class = "nav-item nav-overview", `data-page` = "overview",
        onclick = "eagGoPage('overview')",
        span(class = "nav-badge", style = "--ch-color:#003865", HTML("&#8962;")), "Overview"),
    div(class = "nav-item nav-overview", `data-page` = "profile",
        onclick = "eagGoPage('profile')",
        span(class = "nav-badge", style = "--ch-color:#E87722", HTML("&#9733;")), "Country Profile"),
    lapply(NAV, function(ch) {
      div(class = "nav-group", id = paste0("grp-", ch$id),
        div(class = "nav-chapter", `data-ch` = ch$id, onclick = "eagToggleChapter(this)",
          span(class = "nav-badge", style = paste0("--ch-color:", ch$color), ch$id),
          span(class = "nav-chlabel", ch$label),
          span(class = "nav-arrow", HTML("&#9662;"))),
        div(class = "nav-pages",
          lapply(ch$pages, function(p)
            div(class = "nav-item", `data-page` = p$id,
                onclick = sprintf("eagGoPage('%s')", p$id),
                span(class = "nav-code", p$id), p$title)))
      )
    }),
    div(class = "nav-note",
        "Private preview — an unofficial companion to Education at a Glance.")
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
    tryCatch(eval(q, penv),
      error = function(e)
        shiny::validate(shiny::need(FALSE, paste0("⚠ ", conditionMessage(e)))))
  })
}

# renderStat({ ... }) — a text stat card value; errors render an em-dash.
renderStat <- function(expr) {
  q <- substitute(expr)
  penv <- parent.frame()
  renderText({
    tryCatch({ v <- eval(q, penv); if (is.null(v) || is.na(v)) "—" else v },
      error = function(e) "—")
  })
}

# renderPanelUI({ ... }) — arbitrary HTML block (profile cards, narrative).
renderPanelUI <- function(expr) {
  q <- substitute(expr)
  penv <- parent.frame()
  renderUI({
    tryCatch(eval(q, penv),
      error = function(e) div(class = "err", paste0("⚠ ", conditionMessage(e))))
  })
}
