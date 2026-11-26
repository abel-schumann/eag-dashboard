# Boot check: load the whole app, build the UI, render page bodies to HTML.
# Does NOT hit the network (only exercises structure). Run from shiny/ dir.
setwd(normalizePath("."))
source("global.R")
stopifnot(grepl("OECD\u2019s annual", as.character(PAGES$overview$subtitle), fixed = TRUE))
stopifnot(grepl("I want to know\u2026", as.character(PAGES$overview$ui()), fixed = TRUE))
cat("UTF-8 module text preserved\n")
cat("PAGES registered:", paste(names(PAGES), collapse = ", "), "\n")

ui <- source("ui.R", local = new.env())$value
cat("ui.R built:", class(ui)[1], "\n")

server_fn <- source("server.R", local = new.env())$value
cat("server.R built:", class(server_fn)[1], "\n")

for (id in names(PAGES)) {
  html <- as.character(PAGES[[id]]$ui())
  cat(sprintf("  page %-9s ui -> %d chars, has echarts4rOutput: %s\n",
      id, nchar(html), grepl("echarts4r", html)))
}
cat("BOOT OK\n")
