# Education at a Glance — R Shiny edition

**This is the dashboard** — all development happens here. The original static JS app has
been removed; it remains in git history (see `../CLAUDE.md`, "Recovering the JS edition").

An R Shiny dashboard for the OECD's *Education at a Glance*: educational attainment,
NEET rates, earnings, enrolment, education finance, teacher salaries and more, across
24 indicator pages plus an automated per-country profile. URLs carry the full view state
and are shareable.

## Data architecture: offline-first snapshot, refreshed weekly

Every SDMX query result lives in a local snapshot (`data/snapshot/*.rds`), so pages
render instantly and normal use does not depend on the OECD API. In production, run the
external `tools/snapshot_daemon.R` worker against the same persistent volume as the app;
it keeps the last complete snapshot if a refresh fails. The web process never schedules
refresh work. In development only, a missing query may fall back to a paced live fetch;
production read-only mode fails clearly instead of bypassing the snapshot.

- `tools/build_snapshot.R` — builds/tops up the snapshot by executing every page's
  server logic through every toggle combination (~15–25 min cold; idempotent).
  At a calendar-year rollover, the builder safely rekeys the last complete bodies
  first; the weekly worker then replaces them from the API instead of forcing an
  all-or-nothing cold rebuild.
- `tools/refresh_snapshot.R` — re-fetches every entry and writes the refresh log.
- `tools/snapshot_job.R` / `tools/snapshot_daemon.R` — production job and worker from
  the deployment branch; use them in the Compose sidecar below.

## Run it

```bash
Rscript install.R
Rscript tools/build_snapshot.R
Rscript -e 'shiny::runApp(".", port = 8100, launch.browser = TRUE)'
```

For production-like local deployment:

```bash
docker compose -f docker-compose.yml up --build
```

For a standalone web container, set read-only mode and mount a snapshot volume:

```bash
docker run -e EAG_SNAPSHOT_READ_ONLY=true \
  -v eag-snapshot:/srv/shiny-server/data/snapshot -p 3838:3838 eag-dashboard
```

The Compose setup runs the web app and external snapshot worker with a shared volume.
The worker needs outbound HTTPS to the OECD; the app only needs that access for cache
misses during development. The image health check uses `/healthz/health.json` and should
remain unhealthy until the first complete snapshot is available.

## Features

- Offline-first snapshot with weekly refresh.
- Provenance per panel: exact dataset, filters, observation flags, reference years,
  underlying CSV and OECD Data Explorer link.
- PDF country brief with executive summary, report card, cards and narrative.
- About & Methodology page.
- Per-panel PNG, CSV and share-link controls.
- Event markers on time series and reference years in chart tooltips.

## Layout

```
global.R            catalog + constants + module sourcing + snapshot health hook
ui.R                app shell: header, control bar, sidebar, main
server.R            reactive state and URL routing
R/sdmx.R            SDMX pipeline, snapshot store, shaping helpers
R/charts.R          echarts4r chart factories
R/ui_helpers.R      panels, toggles, sidebar and render helpers
R/pages/*.R         one module per chapter
data/catalog.json   generated dataflow catalog
data/snapshot/      gitignored data snapshot, built and refreshed by tools/
www/                style.css and app.js
tools/              snapshot, verification, E2E and load-test tools
```

All queries are country-independent: they fetch every area and filter in R, so one
snapshot serves every highlight/compare selection.

## Regenerating the catalog

```bash
python tools/update_catalog.py --refresh
python tools/update_catalog.py --check
```

The weekly worker resolves the latest versions from OECD's Data Explorer service and
regenerates complete dimensions, code constraints and labels. It builds and refreshes
a separate `data/snapshot/generation-*/` directory, then atomically publishes `active.json`.
The app picks up that generation on its next data request, without a redeploy. Failed
metadata or data checks retain the previous active generation. Python 3 is included in
the container and is required for the worker. Older generations are retained for rollback;
monitor volume usage and archive obsolete generations during routine maintenance.

## Published observations

Every displayed indicator is selected from OECD observations. OECD-published percentages,
ratios, indices and aggregates are retained as published. The dashboard does not construct
new sums, ratios, complements, ranks, scores or cross-country means. Formatting, sorting,
filtering, year selection and chart coordinates do not change observation values.

## Verifying

- `Rscript tools/test_boot.R` — loads the whole app and renders every page UI.
- `Rscript --vanilla tools/test_requested_changes.R` — base-R regression checks for
  country exclusion, aggregate ordering, labels, exact territorial notices and the
  existing attainment/salary snapshot corrections.
- `node tools/test_chart_updates.js` — checks overview recolouring and source links.
- `Rscript tools/test_improvements.R` — unit checks for chart markers, tooltips and
  snapshot store.
- `Rscript tools/check_page.R R/pages/chapterB.R` — structural page check.
- `Rscript tools/sweep.R` — paced browser sweep of pages.
- `Rscript tools/shoot.R <url> <out.png> [wait_s]` — headless screenshot.
- `Rscript tools/serve_e2e.R 7788` then `Rscript tools/click_test.R http://127.0.0.1:7788`
  — starts the app with `EAG_TEST_FIXTURES=true` and runs strict Chromium assertions
  for nonempty CSV, valid PNG/PDF bytes, tooltip years, navigation, compare state and
  mobile menu. Any failure exits nonzero.

## Reproducibility and load testing

CI, the Docker image and the committed `renv.lock` use R 4.6.1. `install.R` restores
the complete transitive lock by default. Its direct-package pins are retained only as
an explicit development fallback when `EAG_SKIP_RENV=1` is set.

For capacity testing, install the optional `shinyloadtest` package and record a normal
session:

```bash
Rscript tools/load_test.R record https://host/eag recording.log
shinycannon recording.log https://host/eag --workers 5 \
  --loaded-duration-minutes 2 --output-dir run1
Rscript tools/load_test.R report run1 run1.html
```

Run this outside the production host where possible. Test PDF downloads separately,
because headless Chromium work can consume the single open-source Shiny worker.

## Deployment health

The deployment files assume the main branch exposes `GET /healthz/health.json` and that
production sets `EAG_SNAPSHOT_READ_ONLY=true` for the web process.
The health response should report `initializing`, `ready`, `degraded` or `unhealthy`,
and include snapshot entry counts plus the last successful refresh. No user-facing date
is required. The app should also bootstrap or fail clearly when the shared snapshot is
empty; the Compose worker is responsible for creating it.
