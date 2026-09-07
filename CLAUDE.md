# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A dashboard for the OECD's *Education at a Glance* (EAG).

- **`shiny/` — the R Shiny edition. THIS IS THE DASHBOARD.** All development happens here.
  Offline-first (data snapshot under `shiny/data/snapshot/`, refreshed daily by a worker;
  see `shiny/README.md`), echarts4r charts. Read `shiny/README.md` +
  `shiny/PORTING_GUIDE.md` first. R 4.6.1 lives at `C:\Program Files\R\R-4.6.1\bin`
  (packages in the user library `%LOCALAPPDATA%\R\win-library\4.6`); multi-line inline
  `Rscript -e` segfaults on this machine — use script files. Keep queries
  **country-independent** (fetch all areas, filter in R) so the snapshot covers every country.
- **`archive/js-edition/` — the original static JS edition. FROZEN, do not develop here.**
  Kept for reference only. It contains the root app (`index.html` + `js/` + `css/`), the
  `v3/` Data Finder copy, the Cloudflare Pages proxy (`functions/`), the Python catalog
  tooling (`tools/`) and the JS-era design docs (`docs/`). See
  `archive/js-edition/README.md` for what it was and what is known-wrong in it.
- **`SDMX/`** — the OECD DSD generator workbooks (Excel). These are the authority on
  *codelist-wide* semantics that `catalog.js`/the R catalog do not carry: code
  descriptions, parent/child hierarchy and sibling codes. Two of the findings in the
  September 2026 audit were only visible here (see below). Read with python + openpyxl.

## Running it

```bash
cd shiny
Rscript install.R
Rscript tools/build_snapshot.R
Rscript -e 'shiny::runApp(".", port = 8100, launch.browser = TRUE)'
```

Tests (also what CI runs, all offline): `Rscript tools/test_boot.R`,
`tools/test_charts.R`, `tools/test_improvements.R`, `tools/test_value.R`.

Query audit: `python shiny/tools/audit_r_pages.py` statically validates every `fetch_data`
call against the catalog. The OECD API rate-limits hard: ~50 quick requests then long 429
blocks — pace ≥2 s/query, back off ≥90 s, and expect a burst (audit run, agent
spot-checks, browser session) to poison the limiter for many minutes.

## SDMX knowledge (hard-won, verified)

- Structure metadata: `GET {base}/dataflow/OECD.EDU.IMEP/{flowId}/{ver}?references=all`
  (Accept: `application/vnd.sdmx.structure+json`) → ordered dimensions, codelists, and
  `contentConstraints` = codes actually present per dataflow.
- Data: `GET {base}/data/OECD.EDU.IMEP,{flowId},{ver}/{dottedKey}?format=csvfilewithlabels`.
  **404 means "no data for this key", not an error.** HTTP 403 if the User-Agent looks
  like a bot (python urllib default) — send a browser-ish UA from scripts.
- Filter discipline: any chart showing one value per country must pin every multi-code
  dimension; unpinned dims silently produce duplicate rows and arbitrary chart values.
- **A code can be in a codelist yet ABSENT from a flow's data.** `FLOWS[key].areas` lists
  what the constraint allows, not what exists. Verified September 2026: `sal_trend_sta`,
  `sal_trend_act` and `teach_time_trend` **all return 404 for `OECD` and `EU25`** even
  though both codes are in their `areas`. Any "vs OECD average" series on those flows is
  permanently empty — guard series on `length(x$years)` before adding them.
- **Flow semantics ≠ flow name**: `vet_dist` is a distribution of VET students ACROSS
  levels, `mobile_dest` is the origin's share of each HOST's international students,
  `first_time_tert` is a distribution of entrants across levels (sums to 100). True
  within-level VET share and outbound destination splits must be DERIVED from
  `enrol_counts` (see `shiny/R/pages/chapterB.R`).
- **Denominators differ between sibling measures.** `unemp_rate` is `PT_LF_SUB`
  (% of the *labour force*) while `lf_rate` and `inactivity` are `PT_POP_SUB`
  (% of the *population*). A toggle that switches between them cannot carry one shared
  "% of adults" note.
- **`ISCED11_24` / `ISCED11_34` are the GENERAL-programme codes** ("Lower/Upper secondary
  general education"), not whole levels — vocational tracks are excluded. `ISCED11_2` /
  `ISCED11_3` are the whole levels. Never label the former as plain "Lower/Upper secondary".
- **`DIR_EXP` includes R&D.** Per `CL_EXPENDITURE_TYPE` in the finance DSD workbook, its
  sibling `NORD` is "Excluding research and development (R&D)". Any per-student figure
  spanning tertiary therefore embeds research spending and should say so.
- Salary/teaching-time trend indices (`UNIT_MEASURE = IX`) are **2015 = 100** — verified
  against live data (every series is exactly 100.0 at 2015). The DSD itself records no
  base year, so re-verify if the edition changes.
- Derived chart values are valid only when all source observations share a year.
  `latest_by_area` takes each series' own latest year, so combining two series without a
  year check silently mixes vintages. Use `same_year_ratio` / `same_year_add` /
  `same_year_split` (top of `shiny/R/pages/chapterA.R`).
- Subnational reporting units appear beside their parent country in some flows (`UKB`,
  `UKM` beside `GBR` in `sal_actual` / `sal_sta_rel`; Belgian communities elsewhere).
  They pass a naive `^[A-Z]{3}$` test — exclude via `SUBNAT_CODES` (`shiny/global.R`)
  before ranking or averaging, or "Nth of N" is wrong.
- Codes differ per dataflow (attainment uses `ISCED11A_*`, finance `ISCED11_*`). Never
  assume a code exists — check the catalog.

## Conventions

- No ISCED jargon in UI text; countries always labelled via `area_label()`.
- Per-page toggles: `pbtn_group('<page>-<name>', ...)`.
- A panel `note` must survive every state of its own toggles — never hardcode a level or
  population that a toggle can change.
- Windows env: PowerShell 5.1 redirects (`>`) write UTF-16 — generate UTF-8 artifacts via
  the Bash tool or explicit encodings. Git-bash `/tmp` is invisible to Windows Python
  (use `cygpath -w`).

## Repo layout note

The git repository root is this directory (`EAG-dashboard`). `.claude/` is gitignored.
PowerShell 5.1 mangles multi-line `git commit -m` with embedded quotes — commit via the
Bash tool with a heredoc.
