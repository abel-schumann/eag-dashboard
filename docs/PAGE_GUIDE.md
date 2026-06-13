# Page module implementation guide (for chapter agents)

You are writing ONE file: `js/pages/chapter<X>.js`, an ES module exporting `pages`.
Do not modify any other file. Reference example: `js/pages/overview.js` — follow its style.

## Module shape

```js
import { fetchData, val, latestByArea, byYear, uniq } from '../sdmx.js';
import { barH, groupedH, stackedH, line, fmt, areaLabel, PALETTE } from '../charts.js';
import { state, panel, loader, error, pbtnGroup, param } from '../ui.js';

export const pages = {
  A1: { title: '<EXACT title from app.js NAV>', subtitle: '<1-2 sentences, plain language>',
        render() { return `...panels...`; },
        async load() { await Promise.allSettled([...each panel loader...]); } },
  ...
};
```

## APIs (already implemented — use as-is)

- `fetchData(flowKey, filters, {start,end})` → rows. `filters` = `{DIM: 'CODE'}` or
  `{DIM: ['C1','C2']}` (OR). Unspecified dims: wildcard, except single-code dims
  (auto-pinned) and STATISTICAL_OPERATION (auto 'OBS'). Rows have code columns
  (`REF_AREA`, `TIME_PERIOD`, `OBS_VALUE`, …) plus `<DIM>_LABEL` label columns.
- `val(row)` → number|null. `latestByArea(rows)` → Map code→row (latest year).
  `byYear(rows, area)` → `{years, values}`. `uniq(rows, col)`.
- `barH(canvasId, items, {unit,max,decimals,barH})` — items `[{code, value, label?}]`;
  sorts desc, pins OECD/EU/G20 averages, highlights `state.country` orange.
- `groupedH(id, labels, series, opts)` / `stackedH(...)` — series `[{label, data, color?}]`;
  labels = country display names (use `areaLabel(code)`), data arrays aligned to labels.
- `line(id, yearLabels, series, {unit})`.
- `panel({id, kicker, title, note, source, controls})` → HTML. Canvas id is `ch-<id>`,
  loader id `ld-<id>`. `loader(id, true|false)`, `error(id, msg)`.
- `pbtnGroup('A1-view', [['stacked','Stacked'],['grouped','Grouped']], 'stacked')` returns
  toggle buttons HTML (put in `controls` of panel); read with `param('A1-view','stacked')`.
  Changing a toggle or the highlight country re-runs `load()` — make `load()` idempotent.

## Correctness rules (violating these makes silently WRONG charts)

1. For any chart with one value per country you MUST pin every dimension that has more
   than one code in the digest — pick the sensible code (e.g. SEX '_T', the broadest AGE,
   `_T` totals, USD_PPP units, current prices 'V'). Unpinned multi-code dims return
   duplicate rows per country and `latestByArea` will pick an arbitrary one.
2. Only use codes that appear in the digest for that flow. Never invent codes.
3. Restrict REF_AREA only when you need few countries (e.g. trend lines:
   `REF_AREA: [state.country, 'OECD', 'EU25']` — but check 'OECD'/'EU25' exist in the
   flow's areas list in the digest; some salary flows have no OECD aggregate).
4. For grouped/stacked series across countries: fetch once with the dim as an array (or
   wildcard), then build one `latestByArea` map per series code, align on a shared sorted
   country list (sort by the first/total series desc; use `sortItems` pattern from
   overview.js: get order from `barH`-style items of the lead series, or sort manually
   and pin averages first).
5. Wrap each panel's fetch+draw in its own try/catch ending in `loader(id,false)` /
   `error(id, e.message)` — one failing panel must not blank the page.
6. `load()` runs panels with `Promise.allSettled`, never sequential awaits.
7. Time ranges: default start '2015' for cross-country bars (then latestByArea), '2000'
   for trend lines. Don't fetch wider than needed.

## Verification (required)

For EVERY distinct (flow, filter-combination) you use, spot-check the query returns data
BEFORE finalizing code. From the Bash tool:

```
curl -s "https://sdmx.oecd.org/public/rest/data/OECD.EDU.IMEP,<FLOW_ID>,<VERSION>/<KEY>?format=csvfilewithlabels&startPeriod=2020&endPeriod=2024" | head -3
```

KEY = codes joined by `.` in the digest's `dims:` order, empty between dots = wildcard.
Expect a CSV header + data lines; an XML error or empty body means wrong key — fix codes.
(404/NoResults = that combination has no data: choose different codes.)
Report in your final summary: each flow you used, the filters chosen, and rows returned
by your spot-check. If node is unavailable, ensure syntax correctness by careful review;
balanced braces/backticks matter (template literals!).

## Style

- Page = 2–4 panels. Use `<div class="panel-grid">…two panels…</div>` for side-by-side
  pairs, full-width single panels otherwise.
- `kicker`: short category word. `note`: unit/coverage in plain words. `source`:
  `'OECD Education at a Glance, OECD Data Explorer (live SDMX query)'` + flow name if useful.
- Subtitles: informative, non-academic, no jargon. ISCED codes never appear in UI text —
  use words ("upper secondary", "bachelor's or higher").
- Charts must label countries with `areaLabel(code)`, never raw codes.
