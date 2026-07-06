# Education at a Glance — Interactive Dashboard

A zero-build, static web dashboard for the OECD's *Education at a Glance* (EAG), fetching all
data **live** from the [OECD Data Explorer SDMX API](https://sdmx.oecd.org/) (agency
`OECD.EDU.IMEP`). No backend, no build step — just ES modules and [Chart.js](https://www.chartjs.org/) from a CDN.

## Run it

Serve over HTTP (ES modules + `fetch` don't work from `file://`):

```bash
python -m http.server 8000
```

Then open <http://localhost:8000/>.

## Deploy on Cloudflare Pages

The repo is ready for [Cloudflare Pages](https://pages.cloudflare.com/):

1. Cloudflare dashboard → **Workers & Pages → Create → Pages → Connect to Git** and
   select this repository.
2. Build settings: **no framework preset, leave the build command empty, build output
   directory `/`** (it's a static site — nothing to build).
3. Deploy. The site is served openly (no auth gate). `functions/oecd/[[path]].js` deploys
   automatically as a Pages Function: a same-origin proxy for the OECD SDMX API, needed
   because direct cross-origin browser fetches are bot-managed by the OECD's Cloudflare
   (tiny request budget, then 429s without CORS headers). The proxy also edge-caches
   successful responses for a day, shared across all visitors. On localhost (no functions
   runtime) the app falls back to fetching the OECD API directly.

The deployment is kept out of search results by a `<meta name="robots" content="noindex,
nofollow">` tag in `index.html` and `v3/index.html`, and a standing note in the sidebar
tells visitors the site is a private preview that isn't indexed. There is no password —
anyone with the URL can view it.

## What's inside

23 indicator pages across four EAG chapters, plus an overview and an automated **Country
Profile** (headline indicators with ranks, sparklines and a plain-language narrative):

- **A — Education Outcomes & Earnings** (attainment, NEET, labour market, earnings, fields, equity)
- **B — Access, Participation & Progression** (enrolment, VET, tertiary entry, fields, mobility)
- **C — Financial Resources** (EAG-2025 structure: key indicators, then financing by education level)
- **D — Teachers & the Learning Environment** (class size, workforce, salaries, school heads, time, school year)

Pick a **highlight country** and optionally a **compare country** (top bar) — both are
emphasised in every chart, including the trend lines, and links carry the full setup
(`#/A1/DEU/FRA`). Every panel exports PNG/CSV and bar tooltips show each country's
reference year. `v3/` is an experimental copy with an AI data-finder chat (requires an
Anthropic API key).

## Architecture

| Path | Role |
|------|------|
| `js/catalog.js` | Auto-generated SDMX dataflow catalogue (dimensions, codes, country names) |
| `js/sdmx.js` | Data pipeline: SDMX key builder, throttled fetch (via `/oecd` proxy when deployed), CSV parse, 7-day cache with stale fallback |
| `functions/oecd/[[path]].js` | Cloudflare Pages Function: same-origin OECD API proxy + edge cache |
| `js/charts.js` | Chart.js factories (bar / grouped / stacked / line) with OECD styling |
| `js/ui.js` | State, hash router, sidebar nav, panel/loader helpers |
| `js/pages/*.js` | One module per chapter |
| `tools/build_catalog.py` | Regenerates `js/catalog.js` from the live SDMX structure API |

See [`docs/PLAN.md`](docs/PLAN.md) for the full architecture and page map, and
[`CLAUDE.md`](CLAUDE.md) for development notes.

## Data

All figures are fetched at request time from the OECD public SDMX API and cached in the
browser for 7 days. Source: OECD Education at a Glance / OECD Data Explorer.
