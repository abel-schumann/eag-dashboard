# Email draft — request to IT to host the R Shiny dashboard

**To:** IT / Infrastructure
**Subject:** Hosting request — internal R Shiny web app (Education at a Glance dashboard)

Hi [name],

I'd like to publish an internal web dashboard I've built. Unlike our current static
dashboard (plain HTML/JS files that can sit on any web server), this new version is an
**R Shiny application**, which needs a live R server process to run. I've summarised
exactly what it requires below so you can tell me the best way to host it here.

---

## What it is
- An interactive dashboard (charts + tables) for OECD *Education at a Glance* data.
- Built in **R / Shiny**. It serves data from a **local snapshot** (files on disk) that a
  background job refreshes **once a day** from a public OECD API — so normal usage does
  not depend on the API being reachable.
- No database, no login/user accounts of its own, no personal or sensitive data, no
  secrets/API keys to manage.
- Intended audience: internal only (not public). Roughly [N] concurrent users expected.

## Hosting options — I need you to pick the one that fits our environment
Any one of these works; they're listed easiest-first:

1. **Posit Connect** (if we already have it) — I can publish to it directly; it handles
   R, scaling, and access control. Strongly preferred if available.
2. **A Docker container** (I've included a ready-to-build `Dockerfile` + Shiny Server
   config — `docker build -t eag-dashboard shiny/` then run it on port 3838) behind our
   standard reverse proxy, or a **Linux VM running Shiny Server (open source)**.
3. **Posit / shinyapps.io (external SaaS)** — quickest, but the app would run outside our
   network. Only if an externally-hosted internal tool is acceptable.

## Hard requirements (whichever option we choose)
- **R 4.x runtime** (developed/tested on R 4.6.1; 4.3+ is fine) on a Linux server or container.
- **R packages** (installed from CRAN — all binary, no compilation): `shiny`, `echarts4r`,
  `jsonlite`, `httr2`, `memoise`, `shinycssloaders`, plus their dependencies. I include an
  `install.R` script that installs them in one step.
- **Outbound HTTPS access from the server to `https://sdmx.oecd.org` (port 443)** for the
  daily data refresh (and one initial ~20-minute snapshot build at deploy time). This is
  the only external system the server needs to reach; with a warm snapshot the app itself
  serves entirely from local files.
- **A small persistent writable directory** for the data snapshot (`data/snapshot/`,
  tens of MB). In Docker: mount a volume at `/srv/shiny-server/data/snapshot` so the
  snapshot survives restarts.
- **A port to serve on** (Shiny's default is 3838) exposed via our normal internal
  reverse proxy / DNS name, ideally over HTTPS.

## Resources / sizing
- Modest: roughly **1 vCPU and 1–2 GB RAM per concurrent worker process**. A single small
  VM/container is plenty for a handful of users.
- Note on concurrency: Shiny runs single-threaded per R process. **Posit Connect** spins up
  multiple processes automatically; **open-source Shiny Server (and the provided Docker
  image) run ONE R process per app** — fine for a handful of simultaneous users, but for
  more we should run 2–3 container replicas behind the reverse proxy.
- No GPU, no persistent database, no scheduled jobs.

## Access control / security
- The app has **no built-in authentication.** I'd like it restricted to internal staff —
  please put it behind our standard SSO / reverse-proxy auth (or an IP allow-list), the
  same way we protect other internal tools.
- It sets a `noindex` tag so search engines won't list it, but that's not a substitute for
  network-level access control.
- Client browsers optionally load web fonts from Google Fonts (`fonts.googleapis.com`);
  if that's blocked it simply falls back to a system font — not required.

## What I'll provide
- The full source code (a `shiny/` folder in our Git repo — I can share the repo/branch).
- The `install.R` package-install script and a short README with the exact run command.
- A `Dockerfile` + Shiny Server config for the container route (already in the repo).
  One honest caveat: I have no Docker locally, so the image is untested — please do a
  `docker build` smoke-test first; the app itself is heavily tested outside the container.

## Questions for you
1. Do we already run **Posit Connect** or **Shiny Server** anywhere I could publish to?
2. If not, can you provision a **small Linux VM or container** for it? (A ready-to-build
   Dockerfile is included.)
3. Can you confirm the server will be allowed **outbound HTTPS to `sdmx.oecd.org`**?
4. How should we handle **access control** (SSO, reverse-proxy auth, IP allow-list)?

Happy to walk through any of this or hand over the code whenever you're ready.

Thanks,
[Your name]
