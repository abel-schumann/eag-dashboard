# Container image for the Education at a Glance R Shiny dashboard.
# Build context is this shiny/ directory:
#     docker build -t eag-dashboard shiny/
#     docker run --rm -p 3838:3838 eag-dashboard
# Then open http://localhost:3838/
#
# Based on rocker/shiny. Open-source Shiny Server runs one R worker for this app;
# use Posit Connect or multiple container replicas behind the reverse proxy when
# more concurrency is required. R package binaries come from the image's
# preconfigured Posit Package Manager, so the build is fast (no compilation).
FROM rocker/shiny:4.6.1

# System libraries for httr2/curl TLS + Chromium for the PDF country briefs.
RUN apt-get update && apt-get install -y --no-install-recommends \
      libcurl4-openssl-dev libssl-dev libuv1-dev chromium curl python3 && \
    rm -rf /var/lib/apt/lists/*
ENV CHROMOTE_CHROME=/usr/bin/chromium

# Restore the complete transitive dependency lock into the image's site library.
COPY install.R renv.lock /tmp/eag-install/
RUN cd /tmp/eag-install && Rscript install.R && rm -rf /tmp/eag-install

# Serve this single app at the server root (see shiny-server.conf).
COPY shiny-server.conf /etc/shiny-server/shiny-server.conf

# App code + the snapshot tooling (build_snapshot.R / refresh_snapshot.R).
RUN rm -rf /srv/shiny-server/*
COPY global.R ui.R server.R /srv/shiny-server/
COPY R     /srv/shiny-server/R
COPY www   /srv/shiny-server/www
COPY data  /srv/shiny-server/data
COPY tools /srv/shiny-server/tools

# Writable snapshot store. The app serves data from here (offline-first). In
# production, mount the same volume into the external snapshot-worker service in
# docker-compose.yml; do not rely on the web worker to build a cold snapshot.
#   docker run -v eag-snapshot:/srv/shiny-server/data/snapshot -p 3838:3838 eag-dashboard
RUN mkdir -p /srv/shiny-server/data/snapshot && \
    chown -R shiny:shiny /srv/shiny-server

EXPOSE 3838

# The application exposes this endpoint once the snapshot health hook is present.
# It deliberately reports unhealthy while the external worker is initializing.
HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=5 \
  CMD curl -fsS http://127.0.0.1:3838/healthz/health.json | \
       grep -Eq '"status"[[:space:]]*:[[:space:]]*"(ready|degraded)"' && \
       Rscript /srv/shiny-server/tools/snapshot_health.R

# NOTE: set EAG_SNAPSHOT_READ_ONLY=true on the web container. Only the external worker needs OUTBOUND HTTPS to
# https://sdmx.oecd.org. With a complete snapshot, the app itself runs offline.
# The base image's CMD launches Shiny Server.
