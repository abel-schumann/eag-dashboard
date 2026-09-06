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

# Per-bar fill color given an area code and current highlight/compare selection.
bar_color <- function(code, country, country2, default = BAR_COLOR) {
  ifelse(code %in% AVG_CODES, AVG_COLOR,
    ifelse(code == country, HL_COLOR,
      ifelse(!is.null(country2) & code == (country2 %||% ""), CMP_COLOR, default)))
}

# JS axisLabel color / fontWeight functions that emphasise the highlight (orange) and
# compare (teal) categories. `hl`/`cmp` are display labels (area names).
.axislabel_color <- function(hl, cmp) {
  htmlwidgets::JS(sprintf(
    "function(v){var a=%s;if(a.indexOf(v)>=0)return '%s';if(v===%s)return '%s';if(v===%s)return '%s';return '%s';}",
    jsonlite::toJSON(vapply(AVG_CODES, area_label, character(1))), AVG_COLOR,
    jsonlite::toJSON(hl, auto_unbox = TRUE), HL_COLOR,
    jsonlite::toJSON(cmp %||% "", auto_unbox = TRUE), CMP_COLOR, AXIS_COLOR))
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
    e_x_axis(axisLabel = list(color = AXIS_COLOR, fontSize = 11.5, formatter = .axis_number),
             axisLine = list(lineStyle = list(color = "#E1E5EA")),
             splitLine = list(lineStyle = list(color = "#EEF1F4"))) |>
    e_text_style(fontFamily = "system-ui, -apple-system, Segoe UI, sans-serif")
}

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0) b else a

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
  items <- items[.comparison_year_keep(items$code,
    list(list(data = items$value, years = items$year))), , drop = FALSE]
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

  hl  <- area_label(country)
  cmp <- if (!is.null(country2)) area_label(country2) else NULL

  e <- s |>
    e_charts(label) |>
    e_bar(value, legend = FALSE, barWidth = "72%") |>
    e_add_nested("itemStyle", color) |>
    e_flip_coords() |>
    e_y_axis(axisLabel = list(color = .axislabel_color(hl, cmp), fontSize = 11.5,
                             width = 210, overflow = "truncate"),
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
  filtered <- .filter_comparison_series(labels, series)
  labels <- filtered$labels; series <- filtered$series
  if (!length(labels)) {
    return(.empty_chart())
  }
  df <- .wide(labels, series)               # .wide reverses labels AND data together
  df$cat <- factor(df$cat, levels = unique(df$cat))
  cols <- vapply(series, function(s) s$color %||% PALETTE[1], character(1))
  hl  <- area_label(country); cmp <- if (!is.null(country2)) area_label(country2) else NULL
  e <- df |> e_charts(cat)
  for (s in series) e <- e |> e_bar_(s$label, barGap = "10%")
  e |>
    e_flip_coords() |>
    e_color(cols) |>
    e_y_axis(axisLabel = list(color = .axislabel_color(hl, cmp), fontSize = 11.5,
                             width = 210, overflow = "truncate"),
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
}

# ── stackedH: horizontal stacked bars ────────────────────────────
stackedH <- function(labels, series, opts = list(), country = "DEU", country2 = NULL) {
  unit <- opts$unit %||% ""
  filtered <- .filter_comparison_series(labels, series)
  labels <- filtered$labels; series <- filtered$series
  if (!length(labels)) {
    return(.empty_chart())
  }
  df <- .wide(labels, series)               # .wide reverses labels AND data together
  df$cat <- factor(df$cat, levels = unique(df$cat))
  cols <- vapply(series, function(s) s$color %||% PALETTE[1], character(1))
  hl  <- area_label(country); cmp <- if (!is.null(country2)) area_label(country2) else NULL
  e <- df |> e_charts(cat)
  for (s in series) e <- e |> e_bar_(s$label, stack = "stack")
  e |>
    e_flip_coords() |>
    e_color(cols) |>
    e_y_axis(axisLabel = list(color = .axislabel_color(hl, cmp), fontSize = 11.5,
                             width = 210, overflow = "truncate"),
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
}

# ── line: time series ────────────────────────────────────────────
# labels: x-axis (years, character). series: list(list(label, data, color)).
lineChart <- function(labels, series, opts = list()) {
  unit <- opts$unit %||% ""
  if (!length(labels)) {
    return(.empty_chart())
  }
  df <- data.frame(x = as.character(labels), stringsAsFactors = FALSE, check.names = FALSE)
  for (s in series) df[[s$label]] <- s$data
  cols <- vapply(series, function(s) s$color %||% PALETTE[1], character(1))
  e <- df |> e_charts(x)
  for (s in series) e <- e |> e_line_(s$label, smooth = TRUE, connectNulls = TRUE)
  e <- e |>
    e_color(cols) |>
    e_y_axis(min = opts$min %||% NULL,
             axisLabel = list(color = AXIS_COLOR, fontSize = 11.5, formatter = .axis_number),
             splitLine = list(lineStyle = list(color = "#EEF1F4"))) |>
    e_x_axis(axisLabel = list(color = AXIS_COLOR, fontSize = 11.5),
             axisLine = list(lineStyle = list(color = "#E1E5EA"))) |>
    e_tooltip(trigger = "axis", confine = TRUE,
              formatter = .value_formatter(unit, opts$decimals %||% 1, per_series = TRUE,
                                           years_js = .series_years_js(series)),
              backgroundColor = "#14324E", padding = 7,
              textStyle = list(color = "#fff", fontSize = 12),
              extraCssText = "max-width:320px;white-space:normal;") |>
    e_grid(left = 55, right = 30, top = 34, bottom = 30) |>
    e_text_style(fontFamily = "system-ui, -apple-system, Segoe UI, sans-serif") |>
    e_legend(show = TRUE, top = 4, right = 10) |>
    echarts4r::e_aria(enabled = TRUE,
      description = .aria_description(
        paste0("time-series line chart covering years ", min(labels), " to ", max(labels)),
        labels, vapply(series, function(s) s$label, character(1)), unit))
  # Event markers: dashed vertical line + small label at 2008 / 2020 when in range.
  # Repeated e_mark_line calls merge into ONE markLine (data appends, top-level options
  # from the first call win) — so the label must live on each data item, not the markLine.
  for (y in intersect(names(EVENT_YEARS), as.character(labels))) {
    e <- e |> e_mark_line(
      serie = series[[1]]$label,
      data = list(xAxis = y,
                  label = list(formatter = EVENT_YEARS[[y]], position = "insideEndTop",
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
