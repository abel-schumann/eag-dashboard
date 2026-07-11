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

# System libraries for httr2/curl TLS (present in most rocker images; make sure).
RUN apt-get update && apt-get install -y --no-install-recommends \
      libcurl4-openssl-dev libssl-dev && \
    rm -rf /var/lib/apt/lists/*

# R packages the app needs (shiny is already in the base image).
RUN install2.r --error --skipinstalled \
      echarts4r jsonlite httr2 memoise shinycssloaders

# Serve this single app at the server root (see shiny-server.conf).
COPY shiny-server.conf /etc/shiny-server/shiny-server.conf

# App code. Copy only what the app needs (not tools/, cache/, docs).
RUN rm -rf /srv/shiny-server/*
COPY global.R ui.R server.R /srv/shiny-server/
COPY R    /srv/shiny-server/R
COPY www  /srv/shiny-server/www
COPY data /srv/shiny-server/data

# Writable directory for the on-disk SDMX response cache (owned by the shiny user).
RUN mkdir -p /srv/shiny-server/cache && \
    chown -R shiny:shiny /srv/shiny-server

EXPOSE 3838

# NOTE: the server must be allowed OUTBOUND HTTPS to https://sdmx.oecd.org (the app
# fetches its data there on demand). The base image's CMD launches Shiny Server.
