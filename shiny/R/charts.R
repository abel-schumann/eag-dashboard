# R/charts.R — echarts4r chart factories mirroring js/charts.js.
# Each factory returns an echarts4r widget; pages render them with renderEcharts4r().
# Highlight country = orange, compare country = teal, OECD/EU/G20 averages = navy,
# other bars pale blue. Category-axis labels for the highlight/compare country are
# emphasised (colored + bold) via JS axisLabel color functions.

area_label <- function(code) {
  if (is.null(code) || is.na(code)) return(code)
  lbl <- AREA_NAMES[[code]]
  if (exists(".qcollect") && length(.qcollect$active)) {
    for (q in rev(.qcollect$active)) {
      flow_labels <- .area_flow_labels[[q$flow]]
      if (!is.null(flow_labels[[code]])) { lbl <- flow_labels[[code]]; break }
    }
  }
  if (is.null(lbl)) lbl <- code
  parent <- if (code %in% c("BEFL", "BEFR", "BFL", "BFR")) "Belgium"
    else if (code %in% c("UKB", "UKM") || grepl("^GB-", code)) "United Kingdom"
    else if (grepl("^CA[0-9]", code)) "Canada"
    else if (grepl("^ES[0-9]", code)) "Spain"
    else if (grepl("^US[0-9]", code)) "United States" else NULL
  if (!is.null(parent) && !grepl(parent, lbl, fixed = TRUE)) lbl <- paste0(lbl, " (", parent, ")")
  lbl
}

# Number formatter: thousands separator + fixed decimals ("12 345.7").
fmt <- function(v, dec = 1) {
  if (is.null(v) || length(v) == 0 || is.na(v)) return("—")
  formatC(as.numeric(v), format = "f", big.mark = " ", digits = dec)
}

# Countries and published averages share the same descending value order.
sort_items <- function(df) {
  if (!nrow(df)) return(df)
  df <- df[df$code != "RUS", , drop = FALSE]
  df[order(df$value, decreasing = TRUE, na.last = TRUE), , drop = FALSE]
}

# Belgium and the United Kingdom report some indicators by community or nation only;
# selecting the country highlights those parts.
SUBNAT_PARENT <- c(BFL = "BEL", BFR = "BEL", BEFL = "BEL", BEFR = "BEL", UKB = "GBR", UKM = "GBR")
highlight_codes <- function(country) {
  if (is.null(country) || !length(country) || is.na(country) || !nzchar(country)) return(character(0))
  c(country, names(SUBNAT_PARENT)[SUBNAT_PARENT == country])
}
.hl_labels <- function(country) unname(vapply(highlight_codes(country), area_label, character(1)))

# Per-bar fill color given an area code and current highlight/compare selection.
bar_color <- function(code, country, country2, default = BAR_COLOR) {
  ifelse(code %in% AVG_CODES, AVG_COLOR,
    ifelse(code %in% highlight_codes(country), HL_COLOR,
      ifelse(code %in% highlight_codes(country2), CMP_COLOR, default)))
}

# JS axisLabel color functions that emphasise the highlight (orange) and compare (teal)
# categories. `hl`/`cmp` are vectors of display labels (a country and its parts).
.axislabel_color <- function(hl, cmp) {
  htmlwidgets::JS(sprintf(
    "function(v){var a=%s,h=%s,c=%s;if(a.indexOf(v)>=0)return '%s';if(h.indexOf(v)>=0)return '%s';if(c.indexOf(v)>=0)return '%s';return '%s';}",
    jsonlite::toJSON(unname(vapply(AVG_CODES, area_label, character(1)))),
    jsonlite::toJSON(as.character(hl %||% character(0))), jsonlite::toJSON(as.character(cmp %||% character(0))),
    AVG_COLOR, HL_COLOR, CMP_COLOR, AXIS_COLOR))
}

# Event markers drawn on time-series charts (year -> label), mirrors js/charts.js.
EVENT_YEARS <- c("2008" = "Financial crisis", "2020" = "COVID-19")

# Extract the numeric value from an echarts tooltip param. echarts4r emits data points
# as {value: ["39.6","Germany"], ...} — the value/category pair is an array of STRINGS
# (verified) — so: unwrap .value, drop the element that equals the category label, and
# Number() what remains. Takes the whole param object (needs .name/.axisValueLabel).
.JS_NUM <- paste0(
  "function(p){var v=p.value;",
  "if(v&&typeof v==='object'&&!Array.isArray(v)&&('value' in v))v=v.value;",
  "if(Array.isArray(v)){var cat=String(p.name!=null&&p.name!==''?p.name:(p.axisValueLabel||''));",
  "var cand=v.filter(function(x){return x!=null&&x!==''&&String(x)!==cat&&isFinite(Number(x));});",
  "v=cand.length?cand[cand.length-1]:null;}",
  "var n=Number(v);return(v==null||v===''||isNaN(n))?null:n;}")

# Per-series reference years for tooltips: series may carry `years` (aligned to data);
# emit a JS object {seriesName: [yr,...]} REVERSED to match .wide()'s row order.
.series_years_js <- function(series) {
  out <- list()
  for (s in series) {
    if (is.null(s$years)) next
    y <- as.character(rev(s$years)); y[is.na(y)] <- ""
    out[[s$label]] <- y
  }
  if (!length(out)) return("{}")
  as.character(jsonlite::toJSON(out))
}

# Shared tooltip value formatter (JS): "12 345.7 unit (2023)". `years_js` maps series
# name -> per-point reference years for grouped/stacked charts ("{}" to omit).
.value_formatter <- function(unit = "", dec = 1, per_series = FALSE, years_js = "{}") {
  u <- if (nzchar(unit)) paste0(" ", unit) else ""
  u <- as.character(jsonlite::toJSON(u, auto_unbox = TRUE))
  if (per_series) {
    htmlwidgets::JS(sprintf(
      "function(p){var num=%s;var Y=%s;var s='';p.forEach(function(d){var raw=num(d);var v=(raw==null)?'\u2014':raw.toLocaleString('en',{minimumFractionDigits:%d,maximumFractionDigits:%d}).replace(/,/g,' ');var y=(Y[d.seriesName]||[])[d.dataIndex]||'';s+='<div>'+d.marker+' '+d.seriesName+': <b>'+v+%s+'</b>'+(y?' <span style=\"opacity:.65\">('+y+')</span>':'')+'</div>';});return '<b>'+p[0].axisValueLabel+'</b>'+s;}",
      .JS_NUM, years_js, dec, dec, u))
  } else {
    htmlwidgets::JS(sprintf(
      "function(p){var num=%s;var raw=num(p);var v=(raw==null)?'\\u2014':raw.toLocaleString('en',{minimumFractionDigits:%d,maximumFractionDigits:%d}).replace(/,/g,' ');return '<b>'+p.name+'</b><br/>'+v+%s;}",
      .JS_NUM, dec, dec, u))
  }
}

# Item tooltip for barH: value + unit + the bar's reference year, which may differ by
# country (data-vintage transparency, mirrors the JS barH tooltip).
.barh_formatter <- function(unit = "", dec = 1, years = character(0)) {
  u <- if (nzchar(unit)) paste0(" ", unit) else ""
  u <- as.character(jsonlite::toJSON(u, auto_unbox = TRUE))
  years <- as.character(years); years[is.na(years)] <- ""
  htmlwidgets::JS(sprintf(
    "function(p){var num=%s;var yrs=%s;var raw=num(p);var v=(raw==null)?'\\u2014':raw.toLocaleString('en',{minimumFractionDigits:%d,maximumFractionDigits:%d}).replace(/,/g,' ');var y=yrs[p.dataIndex]||'';return '<b>'+p.name+'</b><br/>'+v+%s+(y?' ('+y+')':'');}",
    .JS_NUM, jsonlite::toJSON(years), dec, dec, u))
}

# Keep the screen-reader description useful without enumerating every bar or year.
# Detailed values remain available through the visible tooltip and CSV export.
.aria_description <- function(chart_type, labels, series_labels, unit = "") {
  labels <- unique(as.character(labels))
  series_labels <- unique(as.character(series_labels))
  unit_text <- if (nzchar(unit)) paste0(" The unit is ", unit, ".") else ""
  paste0(
    "This is a ", chart_type, " with ", length(labels), " categories. ",
    "Series shown: ", paste(series_labels, collapse = ", "), ".",
    unit_text,
    " Use the chart tooltip to inspect an individual value and its reference year; ",
    "the CSV button provides the plotted data."
  )
}

# Common echarts styling: axis colors, grid, font. (PNG/CSV exports live in the panel
# footer buttons, not the chart toolbox.)
.style <- function(e, unit = "", x_axis = TRUE) {
  e |>
    e_grid(left = 10, right = 30, top = 34, bottom = 30, containLabel = TRUE) |>
    e_x_axis(axisLabel = list(color = AXIS_COLOR, fontSize = 11.5, formatter = .axis_number, hideOverlap = TRUE),
             axisLine = list(lineStyle = list(color = "#E1E5EA")),
             splitLine = list(lineStyle = list(color = "#EEF1F4"))) |>
    e_text_style(fontFamily = "system-ui, -apple-system, Segoe UI, sans-serif")
}

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0) b else a

# Education systems shown in country comparisons: countries, published averages and the
# Belgian communities and UK nations that report separately (as in Education at a
# Glance). Drops the Canadian, Spanish and US regions some flows report beside countries.
is_system <- function(codes) codes %in% c(AVG_CODES, SUBNAT_CODES) | grepl("^[A-Z]{3}$", codes)
systems_only <- function(x, col = if ("code" %in% names(x)) "code" else "REF_AREA") {
  if (!nrow(x)) return(x)
  x[is_system(x[[col]]), , drop = FALSE]
}

# Long country rankings scroll past their value axis, so tall charts repeat the axis
# along the top. The top axis carries no series; app.js copies the bottom axis scale
# onto it after each render so both show identical ticks.
TOP_AXIS_MIN_ROWS <- 16

# Room for the category labels of a horizontal chart. ECharts sizes the label column
# from a sample of labels on long axes, so a long name (e.g. "European Union (25
# countries)") could be clipped; reserve the width of the longest label instead.
.label_space <- function(e, labels, cap = 224) {
  longest <- max(c(0, nchar(as.character(labels), type = "width")), na.rm = TRUE)
  e$x$opts$grid[[1]]$containLabel <- FALSE
  e$x$opts$grid[[1]]$left <- min(cap, ceiling(longest * 6.3) + 16)
  e
}

.top_axis <- function(e, n_rows, legend = FALSE) {
  if (n_rows < TOP_AXIS_MIN_ROWS) return(e)
  bottom <- e$x$opts$xAxis[[1]]
  e$x$opts$xAxis[[2]] <- list(type = "value", position = "top",
    axisLabel = list(color = AXIS_COLOR, fontSize = 11.5, formatter = .axis_number, hideOverlap = TRUE),
    axisTick = list(show = TRUE), axisLine = list(show = FALSE), splitLine = list(show = FALSE),
    min = bottom$min, max = bottom$max)
  # Room for the top labels (and the legend above them on multi-series charts).
  e$x$opts$grid[[1]]$top <- if (legend) 56 else 30
  htmlwidgets::onRender(e, "function(el){if(window.eagSyncTopAxis)window.eagSyncTopAxis(el);}")
}

# A one-line note under the plot (also part of PNG exports).
.chart_note <- function(e, text) {
  text <- text[nzchar(text)]
  if (!length(text)) return(e)
  e$x$opts$title <- list(list(text = paste(text, collapse = " "), left = 6, bottom = 2,
    textStyle = list(fontSize = 11, fontWeight = "normal", color = "#6D6E71")))
  e$x$opts$grid[[1]]$bottom <- (e$x$opts$grid[[1]]$bottom %||% 30) + 18
  e
}

# Notes on OECD/EU averages that a country ranking does not show: dropped because their
# reference year differs from most countries', or not available at all.
.average_note <- function(before, after, report_absent = c("OECD"), opts = list()) {
  if (isFALSE(opts$avg_note)) return(character(0))
  avg <- c(OECD = "OECD average", EU25 = "EU average")
  lab <- function(code) c(code, area_label(code))
  status <- vapply(names(avg), function(code) {
    keys <- lab(code)
    if (any(after %in% keys)) "shown" else if (any(before %in% keys)) "dropped" else "absent"
  }, character(1))
  dropped <- avg[status == "dropped"]
  absent <- avg[status == "absent" & names(avg) %in% report_absent]
  c(if (length(dropped)) paste0(paste(dropped, collapse = " and "),
      " not shown: reference year differs from most countries."),
    if (length(absent)) paste0(paste(absent, collapse = " and "), " not available for this chart."))
}

# Country labels (not averages or regions) — used to tell country rankings from
# category charts (fields, subjects, levels) that need no average note. is_country()
# lives in ui_helpers.R; chart unit tests load this file on its own.
.has_country <- function(codes) exists("is_country", mode = "function") &&
  any(vapply(codes, is_country, logical(1)))
.is_country_axis <- function(labels) {
  if (!exists("is_country", mode = "function")) return(FALSE)
  codes <- Filter(is_country, names(AREA_NAMES))
  mean(as.character(labels) %in% c(codes, vapply(codes, area_label, character(1)))) > 0.5
}

# Multi-series charts colour the highlighted country's bars orange and the compared
# country's teal, as single-series rankings do. Each series keeps its relative
# lightness (a light blue segment becomes light orange, a dark one dark orange), so the
# legend's category order still reads within the highlighted row.
HL_SHADES  <- c("#F8CBA6", "#F0A05E", "#E87722", "#A9540F")
CMP_SHADES <- c("#A3D9D1", "#4DB3A5", "#00877A", "#00574F")
.shade_index <- function(colour) {
  rgb <- grDevices::col2rgb(colour)[, 1] / 255
  lum <- sum(c(0.2126, 0.7152, 0.0722) * rgb)
  if (lum > 0.72) 1L else if (lum > 0.45) 2L else if (lum > 0.2) 3L else 4L
}
.highlight_rows <- function(e, hl, cmp, cols) {
  if (!length(hl) && !length(cmp)) return(e)
  for (i in seq_along(e$x$opts$series)) {
    k <- .shade_index(cols[[min(i, length(cols))]])
    e$x$opts$series[[i]]$data <- lapply(e$x$opts$series[[i]]$data, function(d) {
      cat <- if (is.list(d) && length(d$value) >= 2) as.character(d$value[2]) else NA_character_
      col <- if (cat %in% hl) HL_SHADES[k] else if (cat %in% cmp) CMP_SHADES[k] else NA_character_
      if (!is.na(col)) d$itemStyle <- list(color = col)
      d
    })
  }
  e
}

# Dashed reference line on the value axis (e.g. 100 for relative earnings, 50 % shares).
.ref_line <- function(e, value) {
  if (is.null(value) || !length(e$x$opts$series)) return(e)
  e$x$opts$series[[1]]$markLine <- list(silent = TRUE, symbol = "none",
    lineStyle = list(type = "dashed", color = "#45525E", width = 1.2),
    label = list(show = FALSE), data = list(list(xAxis = value)))
  e
}

.empty_chart <- function() {
  e <- e_charts() |>
    e_title("No data", left = "center") |>
    echarts4r::e_aria(enabled = TRUE,
      description = "This chart has no observations available for the selected filters.")
  # e_charts() supplies a lone y-axis even without data. ECharts 6 cannot render
  # that incomplete coordinate system; the exception blocks subsequent outputs.
  e$x$opts$yAxis <- NULL
  e
}

# Compare published OECD/EU averages only with the chart's predominant country
# year. Count finite country observations (not aggregates); choose the newer year
# on a tie. Grouped/stacked averages must match in every displayed component.
.comparison_year_keep <- function(keys, series) {
  average_codes <- unique(c("OECD", "EU",
    grep("^(OECD|EU[0-9])", c(names(AREA_NAMES), AVG_CODES), value = TRUE)))
  average_keys <- unique(c(average_codes, vapply(average_codes, area_label, character(1))))
  aggregate_codes <- unique(c(AVG_CODES, average_codes))
  aggregate_keys <- unique(c(aggregate_codes, vapply(aggregate_codes, area_label, character(1))))
  target <- keys %in% average_keys
  keep <- rep(TRUE, length(keys))
  if (!any(target)) return(keep)
  country <- !keys %in% aggregate_keys
  observations <- lapply(series, function(s) {
    years <- if (length(s$years) == length(keys)) as.character(s$years) else rep(NA_character_, length(keys))
    list(years = years, present = is.finite(as.numeric(s$data)))
  })
  years <- unlist(lapply(observations, function(s) s$years[country & s$present]), use.names = FALSE)
  counts <- table(years[!is.na(years) & nzchar(years)])
  if (!length(counts)) { keep[target] <- FALSE; return(keep) }
  reference_year <- max(names(counts)[counts == max(counts)])
  for (i in which(target)) {
    present <- vapply(observations, function(s) s$present[i], logical(1))
    matches <- vapply(observations, function(s)
      !is.na(s$years[i]) && s$years[i] == reference_year, logical(1))
    keep[i] <- any(present) && all(matches[present])
  }
  keep
}

.filter_comparison_series <- function(labels, series) {
  keep <- .comparison_year_keep(labels, series)
  list(labels = labels[keep], series = lapply(series, function(s) {
    s$data <- s$data[keep]
    if (!is.null(s$years)) s$years <- s$years[keep]
    s
  }))
}

# ── barH: horizontal bar, single series ──────────────────────────
# items: data.frame(code, value, year[, label]). opts: list(unit, max, color, decimals).
barH <- function(items, opts = list(), country = "DEU", country2 = NULL) {
  unit <- opts$unit %||% ""; dec <- opts$decimals %||% 1
  items <- items[items$code != "RUS", , drop = FALSE]
  before <- items$code[is.finite(items$value)]
  items <- items[.comparison_year_keep(items$code,
    list(list(data = items$value, years = items$year))), , drop = FALSE]
  note <- if (.has_country(before))
    .average_note(before, items$code[is.finite(items$value)], opts = opts) else character(0)
  if (!nrow(items)) {
    return(.empty_chart())
  }
  if (is.null(items$label)) items$label <- vapply(items$code, area_label, character(1))
  s <- sort_items(items)
  s$color <- bar_color(s$code, country, country2, opts$color %||% BAR_COLOR)
  # echarts category axis runs bottom->top, so reverse to put the top-ranked bar on top.
  s <- s[nrow(s):1, , drop = FALSE]
  s$label <- factor(s$label, levels = unique(s$label))
  yrs <- if (is.null(s$year)) rep("", nrow(s)) else s$year

  hl  <- .hl_labels(country)
  cmp <- .hl_labels(country2)

  e <- s |>
    e_charts(label) |>
    e_bar(value, legend = FALSE, barWidth = "72%") |>
    e_add_nested("itemStyle", color) |>
    e_flip_coords() |>
    e_y_axis(axisLabel = list(color = .axislabel_color(hl, cmp), fontSize = 11.5,
                             width = opts$label_width %||% 210, overflow = "truncate"),
             axisTick = list(show = FALSE), axisLine = list(show = FALSE)) |>
    e_x_axis(max = opts$max %||% NULL) |>
    e_tooltip(trigger = "item", confine = TRUE, formatter = .barh_formatter(unit, dec, yrs),
              backgroundColor = "#14324E", padding = 7,
              textStyle = list(color = "#fff", fontSize = 12),
              extraCssText = "max-width:320px;white-space:normal;") |>
    .style(unit) |>
    e_legend(show = FALSE) |>
    echarts4r::e_aria(enabled = TRUE,
      description = .aria_description(if (isTRUE(opts$dots)) "dot plot" else "horizontal bar chart", s$label, "Value", unit))
  e <- .top_axis(.label_space(e, s$label, cap = (opts$label_width %||% 210) + 14), nrow(s))
  e <- .ref_line(.chart_note(e, c(note, opts$note)), opts$ref_line)
  # Country axes use plain names; reference years remain in the tooltips.
  if (isTRUE(opts$dots)) {
    e$x$opts$series[[1]]$type <- "scatter"
    e$x$opts$series[[1]]$symbolSize <- 10
    e$x$opts$xAxis[[1]]$minInterval <- 1
    e$x$opts$series[[1]]$label <- list(show = TRUE, position = "right",
      formatter = .value_label(dec))
  }
  if (isTRUE(opts$fit_rows)) e <- htmlwidgets::onRender(e, sprintf(
    "function(el){el.style.height='%dpx';var ch=echarts.getInstanceByDom(el);if(ch)ch.resize();}",
    max(340, nrow(s) * 24 + 100)))
  e
}

# ── build a wide df(cat, s1, s2, ...) from labels + list(series) ──
# Reverses BOTH labels and data (echarts' category axis runs bottom->top, so the first
# label must land at the top). Reversing only the labels — as an earlier version did —
# silently pairs every value with the mirror-image category.
.wide <- function(labels, series) {
  df <- data.frame(cat = rev(labels), stringsAsFactors = FALSE, check.names = FALSE)
  for (s in series) df[[s$label]] <- rev(s$data)
  df
}

# ── groupedH: horizontal grouped bars, multiple series ───────────
# labels: category labels (country names). series: list(list(label, data, color)).
groupedH <- function(labels, series, opts = list(), country = "DEU", country2 = NULL) {
  unit <- opts$unit %||% ""
  finite_rows <- function(labels, series) labels[vapply(seq_along(labels), function(i)
    any(vapply(series, function(s) is.finite(as.numeric(s$data[i])), logical(1))), logical(1))]
  before <- finite_rows(labels, series)
  filtered <- .filter_comparison_series(labels, series)
  labels <- filtered$labels; series <- filtered$series
  note <- if (.is_country_axis(before))
    .average_note(before, finite_rows(labels, series), report_absent = "OECD", opts = opts) else character(0)
  if (!length(labels)) {
    return(.empty_chart())
  }
  df <- .wide(labels, series)               # .wide reverses labels AND data together
  df$cat <- factor(df$cat, levels = unique(df$cat))
  cols <- vapply(series, function(s) s$color %||% PALETTE[1], character(1))
  hl  <- .hl_labels(country); cmp <- .hl_labels(country2)
  e <- df |> e_charts(cat)
  for (s in series) e <- e |> e_bar_(s$label, barGap = "10%")
  e <- e |>
    e_flip_coords() |>
    e_color(cols) |>
    e_y_axis(axisLabel = list(color = .axislabel_color(hl, cmp), fontSize = 11.5,
                             width = opts$label_width %||% 210, overflow = "truncate"),
             axisTick = list(show = FALSE), axisLine = list(show = FALSE)) |>
    e_x_axis(max = opts$max %||% NULL) |>
    e_tooltip(trigger = "axis", confine = TRUE,
              formatter = .value_formatter(unit, opts$decimals %||% 1, per_series = TRUE,
                                           years_js = .series_years_js(series)),
              backgroundColor = "#14324E", padding = 7,
              textStyle = list(color = "#fff", fontSize = 12),
              extraCssText = "max-width:320px;white-space:normal;") |>
    .style(unit) |>
    e_legend(show = TRUE, type = "scroll", top = 4, right = 10) |>
    echarts4r::e_aria(enabled = TRUE,
      description = .aria_description("horizontal grouped bar chart", labels,
        vapply(series, function(s) s$label, character(1)), unit))
  e <- .top_axis(.label_space(e, labels, cap = (opts$label_width %||% 210) + 14), length(labels), legend = TRUE)
  .ref_line(.chart_note(.highlight_rows(e, hl, cmp, cols), c(note, opts$note)), opts$ref_line)
}

# ── stackedH: horizontal stacked bars ────────────────────────────
stackedH <- function(labels, series, opts = list(), country = "DEU", country2 = NULL) {
  unit <- opts$unit %||% ""
  finite_rows <- function(labels, series) labels[vapply(seq_along(labels), function(i)
    any(vapply(series, function(s) is.finite(as.numeric(s$data[i])), logical(1))), logical(1))]
  before <- finite_rows(labels, series)
  filtered <- .filter_comparison_series(labels, series)
  labels <- filtered$labels; series <- filtered$series
  note <- if (.is_country_axis(before))
    .average_note(before, finite_rows(labels, series), report_absent = c("OECD", "EU25"), opts = opts) else character(0)
  if (!length(labels)) {
    return(.empty_chart())
  }
  df <- .wide(labels, series)               # .wide reverses labels AND data together
  df$cat <- factor(df$cat, levels = unique(df$cat))
  cols <- vapply(series, function(s) s$color %||% PALETTE[1], character(1))
  hl  <- .hl_labels(country); cmp <- .hl_labels(country2)
  e <- df |> e_charts(cat)
  for (s in series) e <- e |> e_bar_(s$label, stack = "stack")
  e <- e |>
    e_flip_coords() |>
    e_color(cols) |>
    e_y_axis(axisLabel = list(color = .axislabel_color(hl, cmp), fontSize = 11.5,
                             width = opts$label_width %||% 210, overflow = "truncate"),
             axisTick = list(show = FALSE), axisLine = list(show = FALSE)) |>
    e_x_axis(max = opts$max %||% NULL) |>
    e_tooltip(trigger = "axis", confine = TRUE,
              formatter = .value_formatter(unit, opts$decimals %||% 1, per_series = TRUE,
                                           years_js = .series_years_js(series)),
              backgroundColor = "#14324E", padding = 7,
              textStyle = list(color = "#fff", fontSize = 12),
              extraCssText = "max-width:320px;white-space:normal;") |>
    .style(unit) |>
    e_legend(show = TRUE, type = "scroll", top = 4, right = 10) |>
    echarts4r::e_aria(enabled = TRUE,
      description = .aria_description("horizontal stacked bar chart", labels,
        vapply(series, function(s) s$label, character(1)), unit))
  e <- .top_axis(.label_space(e, labels, cap = (opts$label_width %||% 210) + 14), length(labels), legend = TRUE)
  .ref_line(.chart_note(.highlight_rows(e, hl, cmp, cols), c(note, opts$note)), opts$ref_line)
}

# ── dotH: categories (fields, subjects, levels or countries) with one dot per series ──
# For comparing a country with the OECD average across categories, where grouped bars
# get crowded. labels/series as in groupedH; series may carry `years` and `symbol`.
# opts: list(unit, decimals, min, max, scale = TRUE to let the value axis start above 0).
dotH <- function(labels, series, opts = list(), country = NULL, country2 = NULL) {
  unit <- opts$unit %||% ""
  series <- Filter(function(s) any(is.finite(as.numeric(s$data))), series)
  if (!length(labels) || !length(series)) return(.empty_chart())
  df <- .wide(labels, series)
  df$cat <- factor(df$cat, levels = unique(df$cat))
  cols <- vapply(series, function(s) s$color %||% PALETTE[1], character(1))
  hl  <- .hl_labels(country)
  cmp <- .hl_labels(country2)
  e <- df |> e_charts(cat)
  for (s in series) e <- e |> e_scatter_(s$label, symbol_size = s$size %||% 12,
                                         symbol = s$symbol %||% "circle")
  e <- e |>
    e_flip_coords() |>
    e_color(cols) |>
    e_y_axis(axisLabel = list(color = .axislabel_color(hl, cmp), fontSize = 11.5,
                             width = opts$label_width %||% 230, overflow = "truncate"),
             axisTick = list(show = FALSE), axisLine = list(show = FALSE),
             splitLine = list(show = TRUE, lineStyle = list(color = "#F1F3F5"))) |>
    e_x_axis(min = opts$min %||% NULL, max = opts$max %||% NULL, scale = isTRUE(opts$scale)) |>
    e_tooltip(trigger = "axis", confine = TRUE, axisPointer = list(type = "shadow"),
              formatter = .value_formatter(unit, opts$decimals %||% 1, per_series = TRUE,
                                           years_js = .series_years_js(series)),
              backgroundColor = "#14324E", padding = 7,
              textStyle = list(color = "#fff", fontSize = 12),
              extraCssText = "max-width:320px;white-space:normal;") |>
    .style(unit) |>
    e_legend(show = TRUE, type = "scroll", top = 4, right = 10) |>
    echarts4r::e_aria(enabled = TRUE,
      description = .aria_description("dot plot", labels,
        vapply(series, function(s) s$label, character(1)), unit))
  # Optional vertical offsets keep series apart when their values coincide.
  offsets <- if (isTRUE(opts$offset)) seq(-1, 1, length.out = max(2, length(series))) * 6 else rep(0, length(series))
  if (length(series) == 1) offsets <- 0
  for (i in seq_along(e$x$opts$series)) {
    e$x$opts$series[[i]]$itemStyle <- list(borderColor = "#fff", borderWidth = 1, opacity = 0.95)
    e$x$opts$series[[i]]$emphasis <- list(scale = 1.3)
    e$x$opts$series[[i]]$symbolOffset <- c(0, offsets[i])
  }
  e$x$opts$xAxis[[1]]$scale <- isTRUE(opts$scale)
  e <- .top_axis(.label_space(e, labels, cap = (opts$label_width %||% 230) + 14), length(labels), legend = TRUE)
  .ref_line(.chart_note(e, opts$note), opts$ref_line)
}

# Series helpers for category charts that compare the highlight country, the compare
# country and the OECD average. `latest` maps each category key to a latest_by_area()
# frame; categories missing for an area stay NA (never backfilled).
country_series <- function(keys, latest, co, cc = NULL, avg = "OECD", avg_label = "OECD average",
                           avg_first = TRUE) {
  pick <- function(area) list(
    data = vapply(keys, function(k) lba_value(latest[[k]], area), numeric(1)),
    years = vapply(keys, function(k) { y <- lba_year(latest[[k]], area); if (is.na(y)) "" else y }, character(1)))
  avg_series <- if (!is.null(avg)) { p <- pick(avg); list(list(label = avg_label, data = unname(p$data),
    years = unname(p$years), color = AVG_COLOR, symbol = "diamond", size = 13)) }
  out <- list()
  if (is_country(co)) { p <- pick(co); out[[length(out) + 1]] <- list(label = area_label(co),
    data = unname(p$data), years = unname(p$years), color = HL_COLOR) }
  if (is_country(cc) && !identical(cc, co)) { p <- pick(cc); out[[length(out) + 1]] <- list(
    label = area_label(cc), data = unname(p$data), years = unname(p$years), color = CMP_COLOR) }
  if (avg_first) c(avg_series, out) else c(out, avg_series)
}

# ── line: time series ────────────────────────────────────────────
# labels: x-axis (years, character). series: list(list(label, data, color)).
lineChart <- function(labels, series, opts = list()) {
  unit <- opts$unit %||% ""
  if (!length(labels)) {
    return(.empty_chart())
  }
  # Years (and ages) sit on a numeric axis so uneven gaps keep their true spacing;
  # straight segments avoid suggesting values between observations.
  x <- suppressWarnings(as.numeric(as.character(labels)))
  numeric_x <- all(is.finite(x))
  df <- data.frame(x = if (numeric_x) x else as.character(labels), stringsAsFactors = FALSE, check.names = FALSE)
  for (s in series) df[[s$label]] <- s$data
  df <- df[order(if (numeric_x) df$x else seq_len(nrow(df))), , drop = FALSE]
  cols <- vapply(series, function(s) s$color %||% PALETTE[1], character(1))
  e <- df |> e_charts(x)
  for (s in series) e <- e |> e_line_(s$label, smooth = FALSE, connectNulls = TRUE, symbolSize = 5)
  plain <- htmlwidgets::JS("function(v){return String(v);}")
  e <- e |>
    e_color(cols) |>
    e_y_axis(min = opts$min %||% NULL,
             axisLabel = list(color = AXIS_COLOR, fontSize = 11.5, formatter = .axis_number, hideOverlap = TRUE),
             splitLine = list(lineStyle = list(color = "#EEF1F4"))) |>
    e_x_axis(axisLabel = list(color = AXIS_COLOR, fontSize = 11.5, hideOverlap = TRUE,
                              formatter = if (numeric_x) plain else NULL),
             axisLine = list(lineStyle = list(color = "#E1E5EA")),
             splitLine = list(show = FALSE)) |>
    e_tooltip(trigger = "axis", confine = TRUE,
              formatter = .value_formatter(unit, opts$decimals %||% 1, per_series = TRUE,
                                           years_js = .series_years_js(series)),
              backgroundColor = "#14324E", padding = 7,
              textStyle = list(color = "#fff", fontSize = 12),
              extraCssText = "max-width:320px;white-space:normal;") |>
    e_grid(left = 55, right = 30, top = 30, bottom = 62) |>
    e_text_style(fontFamily = "system-ui, -apple-system, Segoe UI, sans-serif") |>
    e_legend(show = TRUE, bottom = 2, left = "center") |>
    echarts4r::e_aria(enabled = TRUE,
      description = .aria_description(
        paste0("line chart covering ", min(labels), " to ", max(labels)),
        labels, vapply(series, function(s) s$label, character(1)), unit))
  if (numeric_x) {
    e$x$opts$xAxis[[1]]$type <- "value"
    e$x$opts$xAxis[[1]]$min <- min(x); e$x$opts$xAxis[[1]]$max <- max(x)
    e$x$opts$xAxis[[1]]$minInterval <- 1
    e$x$opts$xAxis[[1]]$axisPointer <- list(label = list(formatter = plain))
  }
  # Event markers: dashed vertical line with a short label above the plot area.
  # Repeated e_mark_line calls merge into ONE markLine (data appends, top-level options
  # from the first call win) — so the label must live on each data item, not the markLine.
  for (y in intersect(names(EVENT_YEARS), as.character(labels))) {
    e <- e |> e_mark_line(
      serie = series[[1]]$label,
      data = list(xAxis = if (numeric_x) as.numeric(y) else y,
                  label = list(formatter = EVENT_YEARS[[y]], position = "end", distance = 4,
                               fontSize = 10, color = "#6D6E71")),
      symbol = "none", silent = TRUE,
      lineStyle = list(type = "dashed", color = "rgba(109,110,113,0.45)", width = 1))
  }
  e
}

# Numeric axes use the same space grouping as cards and tooltips.
.axis_number <- htmlwidgets::JS("function(v){return Number(v).toLocaleString('en',{maximumFractionDigits:10}).replace(/,/g,' ');}")
.value_label <- function(dec = 0) htmlwidgets::JS(sprintf(
  "function(p){var n=(%s)(p);return n==null?'':n.toLocaleString('en',{maximumFractionDigits:%d}).replace(/,/g,' ');}", .JS_NUM, dec))
