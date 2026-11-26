# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A dashboard for the OECD's *Education at a Glance* (EAG), built as an R Shiny app in
`shiny/`. Offline-first (data snapshot under `shiny/data/snapshot/`, refreshed weekly by a
separate worker; see `shiny/README.md`), echarts4r charts. Read `shiny/README.md` +
`shiny/PORTING_GUIDE.md` first.

The original static JS edition (`index.html` + `js/`, the `v3/` Data Finder copy, the
Cloudflare Pages proxy and its Python catalog tooling) has been **removed from the working
tree**. It is still in git history — see "Recovering the JS edition" below.

- **R versions:** CI and the production image use R 4.6.1 (`.github/workflows/ci.yml`,
  `shiny/Dockerfile`). Local installs vary: on the OECD laptop R 4.5 lives at
  `C:\SmartData\apps\R-4.5\bin` and is not on PATH. Multi-line inline `Rscript -e` has
  segfaulted on this setup — use script files.
- Keep queries **country-independent** (fetch all areas, filter in R) so the snapshot
  covers every country.

## Data policy

Dashboard indicators, profile values and exports use OECD-published observations
unchanged. Do not calculate ratios, sums, complements, rankings, scores, or substitute
cross-country means. Replace an unsupported measure with a relevant published indicator
and update its title, unit, denominator and source together. (This replaced the earlier
approach of deriving within-level VET shares and outbound destination splits from
`enrol_counts`; those derivations and the `same_year_*` helpers no longer exist.)

Refresh Shiny metadata with `python shiny/tools/update_catalog.py`. The production worker
checks current metadata weekly and publishes a complete catalog/snapshot generation. Keep
version-specific keys; never combine an old dimension order with a new version. Version
upgrades that change a flow's shape are held until applied with `--accept <flow>`; flows
with `pinned_version` never move (see `shiny/README.md`, "Regenerating the catalog").
**A newer OECD version can carry less detail** — verified November 2026: `mobile_origin`
1.1 publishes only 7 regional ORIGIN groups (1.0 has 226 origins), so it is pinned to 1.0.
OECD's structure API now answers in SDMX-JSON 2.0 (`dataConstraints`, `role`, `include`,
`{"value": code}` objects); the updater accepts both 1.0 and 2.0.

## Running it

```bash
cd shiny
Rscript install.R
Rscript tools/build_snapshot.R      # optional: without it, dev mode fetches live on cache misses
Rscript -e 'shiny::runApp(".", port = 8100, launch.browser = TRUE)'
```

Tests (all offline, run from `shiny/`) are `tools/test_*.R` plus
`tools/test_update_catalog.py` and the static audit `tools/audit_r_pages.py`; browser E2E
is `tools/serve_e2e.R` + `tools/click_test.R`. The authoritative list, order and env vars
are in `.github/workflows/ci.yml` (e.g. `test_value.R` needs `EAG_TEST_FIXTURES=true
EAG_SNAPSHOT_READ_ONLY=true`).

Query audit: `python shiny/tools/audit_r_pages.py` statically validates every `fetch_data`
call against the catalog. The OECD API rate-limits hard: ~50 quick requests then long 429
blocks — pace ≥2 s/query, back off ≥90 s, and expect a burst (audit run, agent
spot-checks, browser session) to poison the limiter for many minutes.

On the OECD network the corporate proxy intercepts `localhost`; add `127.0.0.1` and
`localhost` to the bypass list or use `curl --noproxy '*'` when probing the local server.
From this machine only R (`httr2`) reaches the OECD API; git-bash `curl` and Python
`urllib` fail at the proxy, so fetch live metadata with R when testing locally. `httr2`
crashes with an old `curl` R package (5.x) — keep packages at the `renv.lock` versions.

## SDMX knowledge (hard-won, verified)

- Structure metadata: `GET {base}/dataflow/OECD.EDU.IMEP/{flowId}/{ver}?references=all`
  (Accept: `application/vnd.sdmx.structure+json`) → ordered dimensions, codelists, and
  `contentConstraints` = codes actually present per dataflow.
- Data: `GET {base}/data/OECD.EDU.IMEP,{flowId},{ver}/{dottedKey}?format=csvfilewithlabels`.
  **404 means "no data for this key", not an error.** HTTP 403 if the User-Agent looks
  like a bot (python urllib default) — send a browser-ish UA from scripts.
- Filter discipline: any chart showing one value per country must pin every multi-code
  dimension; unpinned dims silently produce duplicate rows and arbitrary chart values.
  `shiny/tools/audit_r_pages.py` enforces this; a deliberate wildcard (a chart split by
  that dimension) is declared with `# audit-wildcard: <DIM>` just above the call.
- **A code can be in a codelist yet ABSENT from a flow's data.** `FLOWS[key].areas` lists
  what the constraint allows, not what exists. Verified September 2026: `sal_trend_sta`,
  `sal_trend_act` and `teach_time_trend` **all return 404 for `OECD` and `EU25`** even
  though both codes are in their `areas`. Any "vs OECD average" series on those flows is
  permanently empty — guard series on `length(x$years)` before adding them. Likewise a code
  missing from a flow's content constraints would silently turn that dimension into a
  wildcard (e.g. `enrol_counts` has no `ISCED11_5T8` aggregate), so `build_key`
  (`shiny/R/sdmx.R`) stops with an error instead.
- **Flow semantics ≠ flow name**: `vet_dist` is a distribution of VET students ACROSS
  levels, `mobile_origin` gives each HOST's mobile tertiary students by country of origin
  (so "where do this country's students go" panels read it with the host's mobile students
  as denominator — see B5 in `shiny/R/pages/chapterB.R`), `first_time_tert` is a
  distribution of entrants across levels (sums to 100). Present these published measures
  with their correct denominators; do not re-derive them from counts (see Data policy).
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
- **`repeaters` (DF_UOE_NF_SHARE_RPTR) is the gender split of repeaters** (girls + boys
  = 100 per country), not a repetition rate — verified November 2026. The repetition rate
  (repeaters as % of students, ~1–2 % at primary) is `repetition` (DF_UOE_NF_DIST_RPTR).
- **The stand-alone %-of-GDP flow DF_UOE_INDIC_FIN_GDP (v1.0) stopped at 2020/21.** Expenditure
  as a share of GDP comes from the finance full dataset `exp_full`
  (DF_UOE_FIN_INDIC_SOURCE_NATURE 3.2, data to 2023): pin MEASURE=EXP, EXPENDITURE_TYPE=DIR_EXP,
  PRICE_BASE=_Z, UNIT_MEASURE=PT_B1GQ, Q_SHEET=SOURCE (`EXP_GDP_FILTERS()` in `global.R`).
- **No published "share of VET students within a level" exists** in the student flows or
  the student full database (DF_UOE_NF_STUD_DB repeats `vet_dist`'s across-level
  distribution). Use `enrol_rate` by programme orientation (ISCED11_34 / ISCED11_35, AGE
  Y15T19) instead; never derive the share from counts.
- `exp_staff` / `exp_cur_cap` amounts are in **millions** (UNIT_MULT = 6).
- **Data Explorer links** use the public data space `df[ds]=dsDisseminateFinalDMZ`; the old
  `dsDisseminate` space shows "The space dsDisseminate is invalid" (verified November 2026).
  `data_explorer_url()` (`shiny/R/ui_helpers.R`) also passes `dq` (the chart's merged SDMX
  key) and `pd` (first year) so the link opens on the chart's selection.
- Instruction-time and school-organisation flows (`DSD_EAG_IT`) report Canadian, Spanish and
  US regions (CA10, ES11, US01, …) beside countries. Charts drop them with `systems_only()`
  (`shiny/R/charts.R`) but keep the Belgian communities and UK nations, as EAG does.
- Salary/teaching-time trend indices (`UNIT_MEASURE = IX`) are **2015 = 100** — verified
  against live data (every series is exactly 100.0 at 2015). The DSD itself records no
  base year, so re-verify if the edition changes.
- `latest_by_area` (`shiny/R/sdmx.R`) takes each series' own latest year, so series with
  different reference years must show those years (tooltips carry reference years) rather
  than being silently combined.
- Subnational reporting units appear beside their parent country in some flows (`UKB`,
  `UKM` beside `GBR` in `sal_actual` / `sal_sta_rel`; Belgian communities elsewhere).
  They pass a naive `^[A-Z]{3}$` test — exclude via `SUBNAT_CODES` (`shiny/global.R`)
  before ranking or averaging, or "Nth of N" is wrong.
- Codes differ per dataflow (attainment uses `ISCED11A_*`, finance `ISCED11_*`). Never
  assume a code exists — check `shiny/data/catalog.json`.
- The OECD DSD generator workbooks (Excel, `SDMX/`) are the authority on codelist-wide
  semantics (code descriptions, hierarchy, sibling codes) that the catalog does not carry.
  They are **not in this checkout**; ask the user for them if you need them.

## Conventions

- No ISCED jargon in UI text; countries always labelled via `area_label()`.
- Per-page toggles: `pbtn_group('<page>-<name>', ...)`.
- A panel `note` must survive every state of its own toggles — never hardcode a level or
  population that a toggle can change.
- Windows env: PowerShell 5.1 redirects (`>`) write UTF-16 — generate UTF-8 artifacts via
  the Bash tool or explicit encodings. Git-bash `/tmp` is invisible to Windows Python
  (use `cygpath -w`).

## Recovering the JS edition

The frozen JS edition lived under `archive/js-edition/` up to commit `018b05d`. To read or
restore it: `git show 018b05d:archive/js-edition/README.md`, or
`git checkout 018b05d -- archive` (the README there records its known data-accuracy
issues). If a Cloudflare Pages project still pointed at this repo for the JS app, it no
longer has anything to deploy.

## Repo layout note

The git repository root is this directory (`eag-dashboard`). `.claude/` is gitignored.
PowerShell 5.1 mangles multi-line `git commit -m` with embedded quotes — commit via the
Bash tool with a heredoc.
