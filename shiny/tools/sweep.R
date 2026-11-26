# Paced live sweep: visit each page in its own browser session, screenshot it, and
# probe the DOM for rendered charts / lingering spinners / Shiny output errors.
# Long cooldowns between pages keep the OECD rate limiter happy (and every visit warms
# the shared disk cache). App must already be running.
#   Rscript tools/sweep.R [base] [pages,csv] [cooldown_s] [wait_s]
args  <- commandArgs(trailingOnly = TRUE)
base  <- if (length(args) >= 1) args[[1]] else "http://127.0.0.1:7788"
pages <- strsplit(if (length(args) >= 2) args[[2]] else
                  "A2,A3,A4,B1,B2,B3,B4,C1,C2,C3,C4,C5,D1,D2,D3,D4,D5,D6", ",")[[1]]
cool  <- if (length(args) >= 3) as.numeric(args[[3]]) else 75
wait  <- if (length(args) >= 4) as.numeric(args[[4]]) else 25

fails <- character(0)
for (i in seq_along(pages)) {
  pg <- pages[[i]]
  b <- chromote::ChromoteSession$new()
  b$Page$navigate(sprintf("%s/?page=%s&country=DEU&compare=FRA", base, pg))
  b$Page$loadEventFired(); Sys.sleep(wait)
  ev <- function(js) b$Runtime$evaluate(js, returnByValue = TRUE)$result$value
  canv  <- ev("document.querySelectorAll('#page canvas').length")
  spin  <- ev("Array.from(document.querySelectorAll('#page .shiny-spinner-output-container')).filter(function(e){return e.querySelector('.load-container') && e.querySelector('.load-container').offsetParent !== null;}).length")
  errs  <- ev("JSON.stringify(Array.from(document.querySelectorAll('#page .shiny-output-error')).map(function(e){return e.textContent.trim();}).filter(Boolean).slice(0,4))")
  plen  <- ev("(document.getElementById('page')||{innerHTML:''}).innerHTML.length")
  b$set_viewport_size(width = 1400, height = 1750)
  b$screenshot(sprintf("tools/sweep_%s.png", pg))
  b$close()
  bad <- (plen < 500) || (!is.null(errs) && errs != "[]") || (spin > 0 && canv == 0)
  if (bad) fails <- c(fails, pg)
  cat(sprintf("%-4s canvas=%-2s spinners=%-2s htmllen=%-6s %s %s\n",
      pg, canv, spin, plen, if (bad) "SUSPECT" else "ok", if (errs != "[]") errs else ""))
  if (i < length(pages)) Sys.sleep(cool)
}
cat(if (!length(fails)) "SWEEP OK — all pages rendered\n"
    else paste0("SWEEP: check pages: ", paste(fails, collapse = ", "), "\n"))
