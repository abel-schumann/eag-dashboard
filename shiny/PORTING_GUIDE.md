# Writing / porting a page module

This guide is the contract for page modules in the R Shiny edition (the primary edition
of this dashboard). It was written for the original JS→R port and doubles as the spec
for NEW pages. Follow the working reference implementations **`R/pages/overview.R`**
and **`R/pages/chapterA.R`** (page A1) — read those two files first.

## Snapshot rules (data architecture — MUST follow)

The app is offline-first: every `fetch_data()` result is served from a local snapshot
(`data/snapshot/`), pre-built by `tools/build_snapshot.R` and refreshed weekly. Two rules
keep that working:

1. **Queries must be country-independent.** Never put `rv$country` / `rv$country2` (or
   any per-user value) into `fetch_data()` filters — no `REF_AREA` filter at all. Fetch
   ALL areas and select in R afterwards (`by_year(rows, rv$country)`,
   `rows[rows$REF_AREA == rv$country, ]`, `lba_value(lat, rv$country)`, …). A
   country-dependent query can't be enumerated by the snapshot builder, so those users
   would fall through to slow live fetches.
2. **Toggle values must come from `pbtn_group`** (the builder discovers toggle
   combinations from the rendered UI's `data-input`/`data-value` attributes and executes
   every combination). If a `fetch_data` filter depends on an input that is not a
   pbtn_group value, the builder won't know to snapshot it.

After adding or changing pages, run `Rscript tools/build_snapshot.R` (idempotent) to top
up the snapshot.

## Published observations only

Use `OBS_VALUE` unchanged for every plotted or exported indicator. Do not sum bands,
compute ratios or complements, normalize shares, rank countries or create averages.
Select a relevant published measure when the desired indicator is unavailable and
label its denominator correctly. Invalid codes fail closed; metadata changes must
never silently broaden a query. Run `tools/test_published_values.R` after changing pages.

## The page-module contract

Each page appends to the global `PAGES` list inside a `local({ ... })` block:

```r
local({
  FSRC <- paste0(SRC, " — flowname")          # source line suffix (optional)

  ui <- function() {
    tagList(
      panel("ch_x1_main", "Panel title", kicker = "Kicker",
            note = "sub-note", source = FSRC, height = 1000,
            controls = pbtn_group("x1-age", list(c("Y25T64","25–64"), c("Y25T34","25–34")), "Y25T64")),
      div(class = "panel-grid",
        panel("ch_x1_b", "Second", kicker = "…", note = "…", source = FSRC, height = 1000),
        panel("ch_x1_c", "Third", kicker = "…", note = "…", source = FSRC, height = 340))
    )
  }

  server <- function(input, output, session, rv) {
    output$ch_x1_main <- renderChart({
      age <- input[["x1-age"]] %||% "Y25T64"        # read a toggle, with default
      rows <- fetch_data("flowkey", list(SEX = "_T", AGE = age), start = "2015")
      lat  <- latest_by_area(rows)
      items <- data.frame(code = lat$code, value = lat$value, year = lat$year,
                          stringsAsFactors = FALSE)
      barH(items, list(unit = "%", max = 100), country = rv$country, country2 = rv$country2)
    })
    # ... one renderChart per chart id ...
  }

  PAGES[["X1"]] <<- list(title = "…", subtitle = "…", ui = ui, server = server)
})
```

- One `local({})` block **per page** (chapterB.R has B1…B5 → five blocks; each appends `PAGES[["B3"]] <<- …`).
- Chart output **ids must be globally unique** and identical between `panel("ch_id")` and `output$ch_id`.
  Use underscores, prefix with the page: `ch_b3_entry`. **No hyphens in output ids.**
- Toggle input ids (pbtn_group) mirror the JS keys but keep the hyphen: `"b3-view"`, read as `input[["b3-view"]]`.

## Helper reference (already defined — just call them)

Data (`R/sdmx.R`):
- `fetch_data(flowKey, filters = list(DIM = code | c(codes)), start = "2010", end = default_end_period())` → data.frame. Omit `end` in page code so the current year advances automatically.
  Wildcard a dim by omitting it. `REF_AREA = c("DEU","FRA","OECD")` ORs areas.
- `latest_by_area(rows)` → data.frame with `$code`, `$value` (numeric), `$year`, one row per REF_AREA (latest).
- `lba_value(latest, code)` → single numeric (NA if missing). `lba_year(latest, code)` → year string.
- `lba_pick(latest, codes)` → numeric vector aligned to `codes` (NA where missing).
  This is the R form of JS `codes.map(c => val(m.get(c)))`.
- `by_year(rows, area)` → `list(years = <chr>, values = <num>)`, year-sorted (for line charts).
- `uniq(rows, col)` → unique non-empty values. `val_col(rows)` → numeric OBS_VALUE vector.

Charts (`R/charts.R`) — all take `country`/`country2` for highlight/compare coloring:
- `barH(items, opts, country, country2)` — items = data.frame(code, value, year[, label]).
  opts: `list(unit, max, color, decimals)`. Country axes show plain names throughout the dashboard; tooltips retain reference years. Sorts desc, orders averages alongside countries, colors highlight/compare.
  All country-comparison factories omit OECD/EU averages whose years differ from the most common year among finite country observations (newer year on ties). Pass `year` on bar items and aligned `years` on grouped/stacked series; every displayed average component must match. Time-series charts retain their calendar-year comparisons.
- `groupedH(labels, series, opts, country, country2)` — labels = character vector (area names, already sorted);
  series = `list(list(label=, data=<num aligned to labels>, color=), …)`. opts: `list(unit, max)`.
- `stackedH(labels, series, opts, country, country2)` — same shape as groupedH; segments stack.
- `lineChart(years, series, opts)` — years = character vector; series = `list(list(label=, data=, color=), …)`;
  opts: `list(unit, min)`. No country args (highlight is via explicit series colors).
- `sort_items(data.frame(code, value))` → sorted (all areas descending, NA last). Use to order countries,
  then read `sorted$code` and `vapply(sorted$code, area_label, character(1))` for labels.
- `area_label(code)`, `fmt(v, dec)`, `PALETTE` (see palette note), `HL_COLOR`, `CMP_COLOR`, `SRC`.

UI (`R/ui_helpers.R`): `panel(id, title, kicker, note, source, controls, height)`,
`pbtn_group(input_id, list(c(value,label), …), selected)`,
`renderChart({...})`, `renderStat({...})` (text; returns "—" on error/NA),
`renderPanelUI({...})` (arbitrary HTML/tags).

## Mechanical JS→R conversions

| JS | R |
|----|---|
| `fetchData('flow', {SEX:'_T', AGE:age}, {start:'2015'})` | `fetch_data("flow", list(SEX="_T", AGE=age), start="2015")` |
| `latestByArea(rows)` (a Map) | `latest_by_area(rows)` (a data.frame) |
| `latest.get(c)` then `val(...)` | `lba_value(lat, c)` |
| `codes.map(c => val(m.get(c)))` | `lba_pick(m, codes)` |
| `byYear(rows, area)` → `{years, values}` | `by_year(rows, area)` → `list(years, values)` |
| `param('a1-age','Y25T64')` | `input[["a1-age"]] %||% "Y25T64"` |
| `sortItems(items)` | `sort_items(data.frame(code=, value=))` |
| `state.country` / `state.country2` | `rv$country` / `rv$country2` (may be NULL) |
| `areaLabel(c)` | `area_label(c)` |
| JS `PALETTE[0]` | **R `PALETTE[1]`** (see note) |
| `[...new Set(a)]` | `unique(a)` |
| `arr.filter(Boolean)` | drop NULLs: `Filter(Negate(is.null), arr)` or `x[!is.na(x)]` |
| build `{label, data, color}` series | `list(label=, data=, color=)` |

**PALETTE INDEX SHIFT (critical):** JS arrays are 0-indexed, R is 1-indexed. Every JS
`PALETTE[n]` becomes R `PALETTE[n+1]`. E.g. JS `PALETTE[3]` → R `PALETTE[4]`,
JS `PALETTE[0]` → R `PALETTE[1]`, JS `PALETTE[4]` → R `PALETTE[5]`.

**Trend/line pattern** (see A1 `_trend` and overview `_trend`): fetch all areas without a `REF_AREA` filter, build `by_year` series for
each, compute the union of years, align with `pick <- function(s) s$values[match(years, s$years)]`,
and always color the highlight `HL_COLOR`, compare `CMP_COLOR`, OECD `"#003865"`, EU `"#9DC3E6"`.
Only add the compare series when `!is.null(rv$country2) && rv$country2 != rv$country`.

## Filters & codes

Never guess codes. Look them up: `python -c "import json;d=json.load(open('data/catalog.json'));f=d['FLOWS']['FLOWKEY'];print(f['dims']);[print(k,list(v)[:12]) for k,v in f['codes'].items()]"`.
The JS filters in the source file are already correct — copy them verbatim into `list(...)`.
`fetch_data` auto-pins single-code dims and defaults `STATISTICAL_OPERATION="OBS"`, same as JS.

## Bar chart height

Country-count bars: `height = 1000` (≈50 areas). Small grouped/paired bars: 500–1000 by row
count. Line/time charts: `height = 340`.

## Verify before finishing

From the `shiny/` dir, with R on PATH (e.g. `export PATH="/c/SmartData/apps/R-4.5/bin:$PATH"` on the OECD laptop; CI uses R 4.6.1):

```
Rscript tools/test_boot.R
```

It must print your page ids under "PAGES registered" and, for each, "has echarts4rOutput: TRUE"
with **no error**. This checks structure/syntax without hitting the network. Do NOT run many
live `fetch_data` calls — the OECD API rate-limits hard (≥2s between calls, long 429 blocks);
the parent process runs the consolidated live smoke-test.

Common syntax gotchas: R uses `<-`, `list()` not `{}`, `function(x)` not `x =>`,
`paste0()` not template strings, `if (is.null(x))` not `x ?? y` (use the provided `%||%`).
Every `renderChart`/`output$` line lives inside the `server <- function(...)` body.
Match the reference files' style exactly.
