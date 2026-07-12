# Generate a sample country brief PDF through the real download handler and convert
# its pages to PNGs (tools/brief_p*.png) for visual review.
options(eag.no_refresh = TRUE)
setwd(normalizePath(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(FALSE), value = TRUE)[1])), "..")))
source("global.R")
rv <- reactiveValues(country = "DEU", country2 = "FRA")
srv <- PAGES[["profile"]]$server
wrap <- function(input, output, session) srv(input, output, session, rv)
testServer(wrap, {
  f <- output$pf_brief
  stopifnot(is.character(f), file.exists(f))
  cat("pdf:", file.info(f)$size, "bytes,", pdftools::pdf_info(f)$pages, "pages\n")
  pngs <- pdftools::pdf_convert(f, format = "png", dpi = 110,
                                filenames = "tools/brief_p%d.png")
  cat("pages written:", length(pngs), "\n")
})
