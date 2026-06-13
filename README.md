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

## What's inside

22 indicator pages across four EAG-inspired chapters, plus an overview:

- **A — Education Outcomes & Earnings** (attainment, NEET, employment, earnings, fields, equity)
- **B — Access, Participation & Progression** (enrolment, VET, tertiary entry, fields, mobility)
- **C — Financial Resources** (spending per student, % of GDP, funding sources, budgets, allocation)
- **D — Teachers & the Learning Environment** (class size, workforce, salaries, school heads, time)

Pick a highlight country (top bar) — it's emphasised in every chart and drives the trend panels.

## Architecture

| Path | Role |
|------|------|
| `js/catalog.js` | Auto-generated SDMX dataflow catalogue (dimensions, codes, country names) |
| `js/sdmx.js` | Data pipeline: SDMX key builder, throttled fetch, CSV parse, 7-day cache |
| `js/charts.js` | Chart.js factories (bar / grouped / stacked / line) with OECD styling |
| `js/ui.js` | State, hash router, sidebar nav, panel/loader helpers |
| `js/pages/*.js` | One module per chapter |
| `tools/build_catalog.py` | Regenerates `js/catalog.js` from the live SDMX structure API |

See [`docs/PLAN.md`](docs/PLAN.md) for the full architecture and page map, and
[`CLAUDE.md`](CLAUDE.md) for development notes.

## Data

All figures are fetched at request time from the OECD public SDMX API and cached in the
browser for 7 days. Source: OECD Education at a Glance / OECD Data Explorer.
