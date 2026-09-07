# Education at a Glance — Interactive Dashboard

An interactive dashboard for the OECD's *Education at a Glance* (EAG): educational
attainment, NEET rates, earnings, enrolment, education finance, teacher salaries and more,
across 24 indicator pages plus an automated per-country profile.

Data comes from the [OECD Data Explorer SDMX API](https://sdmx.oecd.org/) (agency
`OECD.EDU.IMEP`).

## The dashboard lives in `shiny/`

The **R Shiny edition** is the dashboard. It is offline-first: every SDMX query result
lives in a local snapshot that a worker refreshes daily, so pages render instantly and
normal use does not depend on the OECD API being reachable.

```bash
cd shiny
Rscript install.R
Rscript tools/build_snapshot.R
Rscript -e 'shiny::runApp(".", port = 8100, launch.browser = TRUE)'
```

See [`shiny/README.md`](shiny/README.md) for the data architecture, Docker deployment and
the test suite, and [`CLAUDE.md`](CLAUDE.md) for development notes and hard-won SDMX
knowledge.

## What's inside

24 indicator pages across four EAG chapters, plus an overview and an automated **Country
Profile** (headline indicators with ranks, distribution strips and a plain-language
narrative):

- **A — Education Outcomes & Earnings** (attainment, NEET, labour market, earnings, fields, equity)
- **B — Access, Participation & Progression** (enrolment, VET, tertiary entry, fields, mobility)
- **C — Financial Resources** (key indicators, then financing by education level)
- **D — Teachers & the Learning Environment** (class size, workforce, salaries, school heads, time, school year)

Pick a **highlight country** and optionally a **compare country** — both are emphasised in
every chart, and URLs carry the full view state so a link reproduces exactly what you see.

## Repository layout

| Path | Role |
|------|------|
| `shiny/` | **The dashboard** — R Shiny, echarts4r, offline-first snapshot |
| `SDMX/` | OECD DSD generator workbooks: the authority on codelist-wide semantics |
| `archive/js-edition/` | The original static JS dashboard. **Frozen, reference only** |
| `.github/workflows/ci.yml` | CI — runs the Shiny test suite |

## The archived JS edition

The project began as a zero-build static JS app fetching live from the SDMX API, deployed
on Cloudflare Pages. It has been superseded by the Shiny edition and is frozen under
[`archive/js-edition/`](archive/js-edition/README.md), which also records the
data-accuracy issues known to remain in it.

**If a Cloudflare Pages project still points at this repository it will now fail**: the
static entry point and its `functions/oecd/` proxy have moved out of the repository root.
Either retire that Pages project or repoint its build output directory to
`archive/js-edition`.

## Data

Source: OECD Education at a Glance / OECD Data Explorer. Figures may differ from the
printed edition where data have been revised.
