# Offline checks for the value features: provenance recording + brief 2.0 content.
options(eag.no_refresh = TRUE)
setwd(normalizePath(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(FALSE), value = TRUE)[1])), "..")))
source("global.R")
ok <- TRUE
chk <- function(w, c) { cat(sprintf("  %-52s %s\n", w, if (isTRUE(c)) "PASS" else "FAIL")); if (!isTRUE(c)) ok <<- FALSE }

cat("== provenance recording (A1) ==\n")
rv <- reactiveValues(country = "DEU", country2 = "FRA")
srvA1 <- PAGES[["A1"]]$server
wrapA1 <- function(input, output, session) srvA1(input, output, session, rv)
testServer(wrapA1, {
  invisible(output$ch_a1_stack)
  qs <- session$userData$provenance[["ch_a1_stack"]]
  chk("3 queries recorded for the stacked chart", length(qs) == 3)
  chk("query has flow name + filters + url", !is.null(qs[[1]]$name) &&
        length(qs[[1]]$filters) == 3 && grepl("^https://sdmx", qs[[1]]$url))
  chk("reference-year range present", !is.null(qs[[1]]$years) && length(qs[[1]]$years) == 2)
  # testServer's mock registerDataObj is a no-op, so stub a session that returns a URL
  stub <- list(registerDataObj = function(name, data, filter) paste0("session/x/dataobj/", name))
  html <- as.character(provenance_ui(qs, stub))
  chk("modal shows flow name", grepl("educational attainment", html, ignore.case = TRUE))
  chk("modal has Data Explorer link", grepl("data-explorer.oecd.org", html))
  chk("modal has raw CSV download", grepl("session/", html) && grepl("Underlying data", html))
})

cat("== country brief 2.0 (real download handler, forced HTML for content checks) ==\n")
options(eag.brief_html = TRUE)
rv2 <- reactiveValues(country = "DEU", country2 = "FRA")
srvPf <- PAGES[["profile"]]$server
wrapPf <- function(input, output, session) srvPf(input, output, session, rv2)
testServer(wrapPf, {
  f <- output$pf_brief
  chk("download produced a file", is.character(f) && file.exists(f))
  if (is.character(f) && file.exists(f)) {
    html <- paste(readLines(f, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    chk("has summary", grepl("<h2>Summary</h2>", html, fixed = TRUE))
    chk("UTF-8 export retains text after Unicode punctuation", grepl("Country Brief</div><h1>", html, fixed = TRUE) && validUTF8(html))
    chk("summary names the key indicators", grepl("Key Education at a Glance indicators", html, fixed = TRUE))
    chk("has table of indicator values", grepl("Indicator values", html) && grepl("<table", html))
    chk("narrative section removed from brief", !grepl("Selected observations", html))
    table_html <- regmatches(html, regexpr('<table class="published-values">.*?</table>', html, perl = TRUE))
    chk("published-values table has country, compare and OECD columns",
        length(table_html) == 1 &&
          grepl("<th>Indicator</th><th>Germany</th><th>France</th><th>Published OECD average</th>",
                table_html, fixed = TRUE))
    row_cells <- if (length(table_html) == 1) {
      body_rows <- regmatches(table_html, gregexpr("<tr><td>.*?</tr>", table_html, perl = TRUE))[[1]]
      vapply(body_rows, function(r) lengths(regmatches(r, gregexpr("<td>", r, fixed = TRUE))), integer(1))
    } else integer()
    chk("published-values rows carry one cell per column", length(row_cells) > 0 && all(row_cells == 4))
    chk("no calculated profile rankings or means", !grepl("top quarter|cross-country average|Compared directly with", html))
    chk("removed peers from brief", !grepl("most similar|Closest education systems", html))
    chk("no onclick handlers left", !grepl("onclick", html))
  }
})
cat("== country brief PDF path (needs Chrome; skipped if unavailable) ==\n")
options(eag.brief_html = FALSE)
has_chrome <- requireNamespace("chromote", quietly = TRUE) &&
  !is.null(tryCatch(chromote::find_chrome(), error = function(e) NULL))
if (has_chrome) {
  rv3 <- reactiveValues(country = "DEU", country2 = NULL)
  wrapPdf <- function(input, output, session) srvPf(input, output, session, rv3)
  testServer(wrapPdf, {
    f <- output$pf_brief
    chk("download produced a file", is.character(f) && file.exists(f))
    if (is.character(f) && file.exists(f)) {
      magic <- readBin(f, "raw", 4)
      chk("file is a real PDF (%PDF magic)", identical(rawToChar(magic), "%PDF"))
      chk("PDF is non-trivial (> 30 KB)", file.info(f)$size > 30000)
    }
  })
} else cat("  (no Chrome found — PDF path skipped)\n")

cat(if (ok) "ALL PASS\n" else "FAILURES\n"); if (!ok) quit(status = 1)
