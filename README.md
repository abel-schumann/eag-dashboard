# Education at a Glance — Interactive Dashboard

An interactive dashboard for the OECD's *Education at a Glance* (EAG): educational
attainment, NEET rates, earnings, enrolment, education finance, teacher salaries and more,
across 20 indicator pages plus an automated per-country profile.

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

20 indicator pages across four EAG chapters, plus an overview and an automated **Country
Profile** (headline indicators with ranks, distribution strips and a plain-language
narrative):

- **A — Education Outcomes & Earnings** (attainment, transition from education to work, labour market outcomes, earnings)
- **B — Access, Participation & Progression** (enrolment, VET, tertiary entry, fields, mobility)
- **C — Financial Resources** (key indicators, then financing by education level)
- **D — Teachers & the Learning Environment** (class size, workforce, salaries of teachers and school heads, teaching time, instruction time, organisation of compulsory education)

Pick a **highlight country** and optionally a **compare country** — both are emphasised in
every chart, and URLs carry the full view state so a link reproduces exactly what you see.

## Repository layout

| Path | Role |
|------|------|
| `shiny/` | **The dashboard** — R Shiny, echarts4r, offline-first snapshot |
| `.github/workflows/ci.yml` | CI — runs the Shiny test suite |
| `CLAUDE.md`, `AGENTS.md` | Development notes and data policy for coding agents |
| `changes.md` | Requested-changes log and implementation status |

## The removed JS edition

The project began as a zero-build static JS app fetching live from the SDMX API, deployed
on Cloudflare Pages. It was superseded by the Shiny edition and has been removed from the
working tree; it remains in git history up to commit `018b05d` under `archive/js-edition/`
(`git checkout 018b05d -- archive` restores it).

**If a Cloudflare Pages project still points at this repository it has nothing left to
deploy** — retire it, or point it at a checkout of `018b05d`.

## Data

Source: OECD Education at a Glance / OECD Data Explorer. Figures may differ from the
printed edition where data have been revised.
