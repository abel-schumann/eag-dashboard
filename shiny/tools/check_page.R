# Isolated structural check for ONE page file (no network, no other in-flight pages).
# Usage from shiny/ dir:  Rscript tools/check_page.R R/pages/chapterB.R
# Loads the framework + the reference pages + your file, then renders each of your
# pages' UI to HTML and confirms it contains chart outputs. Errors here = fix your file.
args <- commandArgs(trailingOnly = TRUE)
target <- if (length(args)) args[[1]] else stop("pass a page file, e.g. R/pages/chapterB.R")
setwd(normalizePath("."))

SKIP_PAGE_AUTOLOAD <- TRUE
source("global.R")                       # framework only (helpers, catalog, NAV)

refs <- c("R/pages/overview.R", "R/pages/chapterA.R")   # reference pages (already working)
for (r in refs) if (normalizePath(r) != normalizePath(target)) source(r, local = FALSE)
before <- names(PAGES)
source(target, local = FALSE)
mine <- setdiff(names(PAGES), before)

cat("Pages added by", target, ":", paste(mine, collapse = ", "), "\n")
if (!length(mine)) stop("your file registered no pages — check PAGES[['X']] <<- ...")
ok <- TRUE
for (id in mine) {
  p <- PAGES[[id]]
  html <- tryCatch(as.character(p$ui()), error = function(e) { cat("  UI ERROR", id, ":", conditionMessage(e), "\n"); ok <<- FALSE; "" })
  has <- grepl("echarts4r", html)
  cat(sprintf("  %-4s ui -> %5d chars, charts: %s, title: %s\n", id, nchar(html), has,
              !is.null(p$title)))
  if (!has && nchar(html) > 0) { cat("  WARN", id, "has no echarts4rOutput\n") }
  if (is.null(p$server)) { cat("  ERROR", id, "has no server function\n"); ok <- FALSE }
}
cat(if (ok) "CHECK OK\n" else "CHECK FAILED\n")
