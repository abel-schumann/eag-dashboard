# JS edition — ARCHIVED

This is the original *Education at a Glance* dashboard: a zero-build static web app
(ES modules + Chart.js from a CDN) that fetched live from the OECD SDMX API.

**It is frozen. Do not develop here.** The dashboard is now the R Shiny edition in
[`shiny/`](../../shiny/). This tree is kept for reference and for the features that were
never ported.

## What is in here

| Path | Role |
|------|------|
| `index.html`, `js/`, `css/` | The main JS dashboard |
| `v3/` | "Data Finder Edition" — a copy adding an AI chatbot that finds any OECD education dataset (needs a user-supplied Anthropic API key) |
| `functions/oecd/[[path]].js` | Cloudflare Pages Function: same-origin SDMX proxy + edge cache |
| `tools/` | Python catalog tooling (`build_catalog.py`, `audit_pages.py`, `digest.py`) |
| `docs/` | JS-era architecture notes and page map (`PLAN.md`, `PAGE_GUIDE.md`) |

To run it locally: `python -m http.server 8000` from this directory (ES modules and
`fetch` do not work from `file://`).

**Deployment note:** these files used to sit at the repository root, which is what
Cloudflare Pages expected. Moving them here breaks any Pages project still pointing at
this repo — in particular the `/oecd` proxy, which Pages only picks up from a `functions/`
directory at the configured build output root.

## Not ported to the Shiny edition

The **v3 Data Finder chatbot** has no R equivalent. It searched all 142 `OECD.EDU.IMEP` +
`OECD.EDU.ECS` dataflows and built queries through a deterministic core (catalog
validation, confirm-before-fetch, machine-generated captions) with the model only ever
*selecting* catalog items, never seeing data values. Worth porting if that capability is
wanted again.

## Known data-accuracy issues remaining in this archive

A September 2026 audit compared every panel's description against what its SDMX query
actually returns. The findings were fixed in the Shiny edition; this archive was mostly
frozen as-is. What was and was not fixed here:

**Fixed in this tree**
- `js/pages/chapterB.js` — within-level VET share and outbound destinations derived from
  `enrol_counts`; first-time-entrants relabelled as a distribution; self-origin filter.
  Backported into `v3/js/pages/chapterB.js` (with `v3/js/catalog.js` refreshed so it
  carries `enrol_counts` / `mobile_counts`).
- `v3/js/pages/profile.js` — "OECD average" now uses the fetched OECD row rather than an
  unweighted mean; subnational units excluded from country ranks.

**Still wrong here (fixed only in `shiny/`)**
- **No year-alignment guard.** `latestByArea` takes each series' own latest year, so any
  panel combining separately-fetched series can mix vintages: derived values (`a4-distr`,
  `c1-staff`, `c1-curcap`) and 100%-stacks (`a1-stack`, `a2-comp`, `b3-inst`, the four
  `c*-fund` panels, `d2-age`). Shiny uses `same_year_ratio` / `same_year_split`.
- `js/pages/profile.js` (root copy only) still labels an unweighted cross-country mean as
  "the OECD average", and still counts `UKB`/`UKM` as countries in ranks.
- `a3-lm` says "% of adults (25–64)" for all three toggles, but unemployment is
  `PT_LF_SUB` (% of the labour force) while the other two are `PT_POP_SUB`.
- `a5-emp` / `a5-earn` omit "triennial data"; `a1-trend` labels `EU25` as "EU average".
- Chapter D labels `ISCED11_24` / `ISCED11_34` as plain "Lower/Upper secondary" though
  they are the general-programme-only codes; `d2-age`'s note hardcodes "primary level"
  under a live toggle; `d3-trend` and `d5-ttrend` draw an "OECD average" series that is
  permanently empty (those flows return 404 for `OECD`).
- `c1-gov` caps the axis at 15% but Indonesia (17.4) and South Africa (17.2) exceed it;
  `c1-usd` does not disclose that `DIR_EXP` includes tertiary R&D.
- `v3/js/chat.js` — `MEASURE` / `UNIT_MEASURE` are never auto-pinned, so either can become
  the free dimension of a `bydim` chart; the caption then reports only `rows[0]`'s unit
  while the chart may mix incompatible units (72 of 142 catalog flows have several
  `UNIT_MEASURE` codes; 26 mix families such as days / grades / percentages). Neither the
  caption nor the confirmation card names the breakdown dimension.
