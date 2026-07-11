# Real headless screenshot with a wall-clock wait (lets the Shiny websocket deliver
# dynamic UI + charts). Usage: Rscript tools/shoot.R <url> <out.png> [wait_secs]
args <- commandArgs(trailingOnly = TRUE)
url <- args[[1]]; out <- args[[2]]
wait <- if (length(args) >= 3) as.numeric(args[[3]]) else 12
b <- chromote::ChromoteSession$new()
b$Page$navigate(url)
b$Page$loadEventFired()
Sys.sleep(wait)                       # real time for websocket + live OECD fetch + echarts
b$set_viewport_size(width = 1400, height = 1750)
b$screenshot(out, cliprect = NULL)
b$close()
cat("wrote", out, "-", file.info(out)$size, "bytes\n")
