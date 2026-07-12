# Probe the live app's DOM after a real wait. Prints #page innerHTML length,
# any Shiny output-error text, and a snippet.
args <- commandArgs(trailingOnly = TRUE)
url <- args[[1]]; wait <- if (length(args) >= 2) as.numeric(args[[2]]) else 12
b <- chromote::ChromoteSession$new()
b$Page$navigate(url); b$Page$loadEventFired(); Sys.sleep(wait)
ev <- function(js) b$Runtime$evaluate(js, returnByValue = TRUE)$result$value
cat("#page innerHTML length:", ev("document.getElementById('page') ? document.getElementById('page').innerHTML.length : -1"), "\n")
cat("panels in #page:", ev("document.querySelectorAll('#page .panel').length"), "\n")
cat("echarts canvases:", ev("document.querySelectorAll('#page canvas').length"), "\n")
cat("output errors:", ev("JSON.stringify(Array.from(document.querySelectorAll('.shiny-output-error')).map(e=>e.textContent).slice(0,3))"), "\n")
cat("stat st_tert text:", ev("(document.getElementById('st_tert')||{}).textContent || '(none)'"), "\n")
cat("#page snippet:", substr(ev("document.getElementById('page').innerHTML"), 1, 300), "\n")
b$close()
