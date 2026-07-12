# Container image for the Education at a Glance R Shiny dashboard.
# Build context is this shiny/ directory:
#     docker build -t eag-dashboard shiny/
#     docker run --rm -p 3838:3838 eag-dashboard
# Then open http://localhost:3838/
#
# Based on rocker/shiny, which bundles Shiny Server (handles multiple worker
# processes for concurrent users). R package binaries come from the image's
# preconfigured Posit Package Manager, so the build is fast (no compilation).
FROM rocker/shiny:4.4.2

# System libraries for httr2/curl TLS + Chromium for the PDF country briefs.
RUN apt-get update && apt-get install -y --no-install-recommends \
      libcurl4-openssl-dev libssl-dev chromium && \
    rm -rf /var/lib/apt/lists/*
ENV CHROMOTE_CHROME=/usr/bin/chromium

# R packages the app needs (shiny is already in the base image).
RUN install2.r --error --skipinstalled \
      echarts4r jsonlite httr2 shinycssloaders chromote

# Serve this single app at the server root (see shiny-server.conf).
COPY shiny-server.conf /etc/shiny-server/shiny-server.conf

# App code + the snapshot tooling (build_snapshot.R / refresh_snapshot.R).
RUN rm -rf /srv/shiny-server/*
COPY global.R ui.R server.R /srv/shiny-server/
COPY R     /srv/shiny-server/R
COPY www   /srv/shiny-server/www
COPY data  /srv/shiny-server/data
COPY tools /srv/shiny-server/tools

# Writable snapshot store. The app serves data from here (offline-first) and spawns a
# daily refresh; a snapshot miss falls back to a live fetch. Mount a volume at this
# path so the snapshot survives container restarts:
#   docker run -v eag-snapshot:/srv/shiny-server/data/snapshot -p 3838:3838 eag-dashboard
# To pre-warm every page once after first deploy (recommended; ~15-25 min):
#   docker exec <container> Rscript /srv/shiny-server/tools/build_snapshot.R
RUN mkdir -p /srv/shiny-server/data/snapshot && \
    chown -R shiny:shiny /srv/shiny-server

EXPOSE 3838

# NOTE: the server needs OUTBOUND HTTPS to https://sdmx.oecd.org for the snapshot
# build/refresh and cache misses; with a warm snapshot the app itself runs offline.
# The base image's CMD launches Shiny Server.
