# Live smoke test: drive the running app through a set of pages in one browser session
# (so the disk cache warms and we stay under the OECD rate limit), reporting for each page
# the panel/canvas counts and any Shiny output errors.
#
# Usage (app must be running, e.g. on :7788):
#   Rscript tools/smoke.R http://127.0.0.1:7788 overview,profile,A1,B1,C1,D1 [wait_s]
args <- commandArgs(trailingOnly = TRUE)
base  <- if (length(args) >= 1) args[[1]] else "http://127.0.0.1:7788"
pages <- if (length(args) >= 2) strsplit(args[[2]], ",")[[1]] else c("overview", "profile", "A1", "B1", "C1", "D1")
wait  <- if (length(args) >= 3) as.numeric(args[[3]]) else 14

b <- chromote::ChromoteSession$new()
ev <- function(js) b$Runtime$evaluate(js, returnByValue = TRUE)$result$value
fail <- 0
for (pg in pages) {
  b$Page$navigate(sprintf("%s/?page=%s&country=DEU&compare=FRA", base, pg))
  b$Page$loadEventFired(); Sys.sleep(wait)
  panels <- ev("document.querySelectorAll('#page .panel').length")
  canv   <- ev("document.querySelectorAll('#page canvas').length")
  errs   <- ev("JSON.stringify(Array.from(document.querySelectorAll('.shiny-output-error')).map(e=>e.textContent.trim()).filter(Boolean).slice(0,4))")
  plen   <- ev("(document.getElementById('page')||{}).innerHTML ? document.getElementById('page').innerHTML.length : 0")
  bad <- (errs != "[]" && !is.null(errs)) || plen < 200
  if (bad) fail <- fail + 1
  cat(sprintf("%-9s panels=%-2s canvas=%-2s htmllen=%-6s %s%s\n",
      pg, panels, canv, plen, if (bad) "FAIL " else "ok   ",
      if (errs != "[]") errs else ""))
}
b$close()
cat(if (fail == 0) "SMOKE OK\n" else sprintf("SMOKE: %d page(s) had issues\n", fail))
