# Email draft — request to IT to host the R Shiny dashboard

**To:** IT / Infrastructure
**Subject:** Hosting request — internal R Shiny web app (Education at a Glance dashboard)

Hi [name],

I'd like to publish an internal web dashboard I've built. Unlike the current static
dashboard, this version is an **R Shiny application** and needs a live R server process.

## What it is

- Interactive dashboard for OECD *Education at a Glance* data.
- A local, persistent snapshot is refreshed weekly by a separate worker from the public
  OECD API, so normal use does not depend on the API being reachable.
- No database, user accounts, personal data, secrets or API keys.
- Intended audience: internal staff; roughly [N] concurrent users expected.

## Preferred hosting

1. **Posit Connect**, if available; it handles R, scaling and access control.
2. **Docker Compose** behind the standard reverse proxy. The repository includes a
   `Dockerfile` and `docker-compose.yml` with one Shiny web service and one snapshot
   worker sharing a persistent volume.
3. A Linux VM running open-source Shiny Server, with the snapshot worker scheduled by
   cron, systemd or an equivalent platform service.

## Hard requirements

- R 4.6.1 in the supplied production image, matching the developer machine and CI.
- R packages: `shiny`, `echarts4r`, `jsonlite`, `httr2`, `shinycssloaders` and
  `chromote`, plus their dependencies, restored from the committed R 4.6.1
  `renv.lock` by `install.R` during the image build.
- Outbound HTTPS from the **snapshot worker** to `https://sdmx.oecd.org` on port 443 for
  the initial build and weekly refresh. The web app only needs external access for
  development cache misses.
- A persistent volume for `data/snapshot/`, mounted read-only by the web app and
  read-write by the snapshot worker.
- A reverse-proxy route and HTTPS on the normal internal DNS name.
- The deployment should expose `/healthz/health.json` to the orchestrator. It reports
  whether the snapshot is initializing, ready, degraded or unhealthy.

## Resources and concurrency

The app needs no GPU or database. Open-source Shiny Server runs one R worker per app;
for more than a handful of simultaneous users, use Posit Connect or two or three
container replicas behind the reverse proxy. The repository includes a
`tools/load_test.R` recording/report scaffold. PDF generation should be included in
capacity tests because it launches headless Chromium.

## Access control and security

The app has no built-in authentication. Please protect it with the standard internal
SSO, reverse-proxy authentication or IP allow-list. The `noindex` tag is not a security
control. The browser uses system fonts and makes no font request to an external service.

## Validation supplied

CI builds the image and runs a Chromium browser suite against an offline fixture. The
suite fails on empty CSV, invalid PNG, HTML instead of PDF, missing tooltip years, or
broken navigation, compare-country state and mobile menu behaviour.

## Questions

1. Do we already run Posit Connect or Shiny Server?
2. If not, can IT provision a small Linux container or VM for the Compose deployment?
3. Can the snapshot worker reach `sdmx.oecd.org` over HTTPS?
4. Which SSO/reverse-proxy access-control pattern should be used?
5. Can IT provide the shared persistent volume and configure readiness checks against
   `/healthz/health.json`?

Thanks,

[Your name]
