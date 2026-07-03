# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A zero-build, static web dashboard for the OECD's *Education at a Glance* (EAG), fetching all
data live from the OECD SDMX API (agency `OECD.EDU.IMEP`). ES modules, Chart.js 4 from CDN, no
package.json, no bundler, no tests. `eag_dashboard.html` is an older single-file prototype kept
for reference — the real app is `index.html` + `js/` + `css/`.

There is a single edition (there used to be a `v2/` "Companion Edition"; it was promoted to
the root and is now the only version). It includes: a **Country Profile** page (`js/pages/
profile.js`, automated country note with ranks/sparklines/narrative/nearest-neighbours), a
**compare-with** second country (`state.country2`, teal in every bar chart), a per-panel
**PNG/CSV/copy-link toolbar** (`.ptool` buttons in `ui.js` panel(), handled in `charts.js`),
**event markers** (2008/COVID) on time-series charts, and IP-based default country
(`geolocateDefault()` in `ui.js`, `ipapi.co`, guarded by `countryPinned`).

## Running it

Serve over HTTP (ES modules + fetch don't work from `file://`):

```powershell
python -m http.server 8000   # then open http://localhost:8000/
```

Debugging surface: browser devtools console — every SDMX fetch is logged with the `[sdmx]`
prefix (flow key, full URL, row count).

Query audit: `python tools/audit_pages.py [--live]` statically validates every `fetchData`
call against the catalog (unknown flows/dims/codes, unpinned multi-code dims) and with
`--live` fetches each resolved query (incl. every toggle option) flagging zero-row results.
The OECD API rate-limits hard: ~50 quick requests then long 429 blocks — pace ≥2 s/query,
back off ≥90 s, and expect a burst (audit run, agent spot-checks, browser session) to poison
the limiter for many minutes. Positives cache in `tools/.live_cache.json`.

Headless visual checks: `.verify/` has a Chrome rig — see `.verify/drive.html` (same-origin
iframe harness driven via `chrome --headless=new --dump-dom`; use `--timeout=NNNNN` for real
waits, NOT `--virtual-time-budget`, which outruns real network fetches).

## Architecture

Read `docs/PLAN.md` first — it is the authoritative architecture and page map. Briefly:

- `js/catalog.js` — **AUTO-GENERATED** by `tools/build_catalog.py` (never edit by hand;
  rerun the script to refresh). Exports `FLOWS` (per dataflow: ordered `dims`, available
  `areas`, allowed `codes` with labels — extracted from SDMX content constraints) and
  `AREA_NAMES`.
- `js/sdmx.js` — pipeline. `fetchData(flowKey, filters)` builds a dotted SDMX key in
  `FLOWS[k].dims` order (empty = wildcard, `+` = OR), auto-pins dims that have exactly one
  allowed code plus `STATISTICAL_OPERATION='OBS'`, fetches `csvfilewithlabels` CSV, caches
  by URL. Shaping helpers: `val`, `latestByArea`, `byYear`, `uniq`.
- `js/ui.js` — `state` ({page, country, params}), hash router (`#/A1`), sidebar nav builder,
  `panel()`/`loader()`/`error()`/`pbtnGroup()` helpers. Page lifecycle: `render()` once
  (lazy), `load()` on every visit / country change / toggle click.
- `js/charts.js` — Chart.js factories `barH`/`groupedH`/`stackedH`/`line`; `barH` sorts
  desc, pins OECD/EU/G20 averages on top, highlights `state.country` in orange.
- `js/app.js` — NAV chapter/page map (titles here are canonical) + boots `ui.boot`.
- `js/pages/*.js` — one module per chapter exporting `pages = {A1: {title, subtitle,
  render, load}}`. Implementation rules for these live in `docs/PAGE_GUIDE.md`.

## SDMX knowledge (hard-won, verified)

- Structure metadata: `GET {base}/dataflow/OECD.EDU.IMEP/{flowId}/{ver}?references=all`
  (Accept: `application/vnd.sdmx.structure+json`) → ordered dimensions, codelists, and
  `contentConstraints` = codes actually present per dataflow.
- Data: `GET {base}/data/OECD.EDU.IMEP,{flowId},{ver}/{dottedKey}?format=csvfilewithlabels`.
  404 means "no data for this key", not an error. HTTP 403 if the User-Agent looks like a
  bot (python urllib default) — send a browser-ish UA from scripts; browser fetch is fine.
- Filter discipline: any chart showing one value per country must pin every multi-code
  dimension; unpinned dims silently produce duplicate rows and arbitrary chart values.
- Codes differ per dataflow (attainment uses `ISCED11A_*`, finance `ISCED11_*`). Never
  assume a code exists — check `FLOWS[key].codes` or run `python tools/digest.py <flowkey>`
  for a readable dump of a flow's dims/codes.

## Conventions

- DOM ids: canvas `ch-<panelId>`, loader `ld-<panelId>`, nav `data-page` attributes.
- Per-page toggles: `pbtnGroup('<page>-<name>', ...)` stores into `state.params`.
- No ISCED jargon in UI text; countries always labelled via `areaLabel()`.
- Windows env: PowerShell 5.1 redirects (`>`) write UTF-16 — generate UTF-8 artifacts via
  the Bash tool or explicit encodings. Git-bash `/tmp` is invisible to Windows Python
  (use `cygpath -w`).

## Repo layout note

The git repository root is this directory (`EAG-dashboard`). `.claude/` is gitignored.
PowerShell 5.1 mangles multi-line `git commit -m` with embedded quotes — commit via the
Bash tool with a heredoc.
