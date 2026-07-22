# Deterministic browser assertions for the Shiny app.
# This file intentionally tests the user-visible contract rather than implementation
# details: downloads are validated by magic bytes, navigation by rendered output, and
# the tooltip by its displayed reference year.

run_e2e <- function(base = "http://127.0.0.1:7788") {
  if (!requireNamespace("chromote", quietly = TRUE))
    stop("chromote is required for browser tests")

  dl <- file.path(tempdir(), "eag-e2e-downloads")
  dir.create(dl, showWarnings = FALSE, recursive = TRUE)
  unlink(list.files(dl, full.names = TRUE), force = TRUE)
  b <- chromote::ChromoteSession$new()
  on.exit(try(b$close(), silent = TRUE), add = TRUE)
  b$Browser$setDownloadBehavior(behavior = "allow", downloadPath = normalizePath(dl))
  ev <- function(js) b$Runtime$evaluate(js, returnByValue = TRUE)$result$value
  failures <- character(0)
  check <- function(ok, label) {
    if (isTRUE(ok)) cat("PASS ", label, "\n", sep = "")
    else failures <<- c(failures, label)
  }
  wait_js <- function(js, timeout = 40, pause = 0.25) {
    for (i in seq_len(ceiling(timeout / pause))) {
      value <- tryCatch(ev(js), error = function(e) NULL)
      if (isTRUE(value) || identical(value, "true") || identical(value, 1)) return(TRUE)
      Sys.sleep(pause)
    }
    FALSE
  }
  wait_file <- function(ext, timeout = 45) {
    pat <- paste0("[.]", ext, "$")
    for (i in seq_len(ceiling(timeout / 0.5))) {
      f <- list.files(dl, pattern = pat, full.names = TRUE)
      if (length(f)) return(f[[1]])
      Sys.sleep(0.5)
    }
    NULL
  }
  clear_downloads <- function() unlink(list.files(dl, full.names = TRUE), force = TRUE)
  navigate <- function(page, country = "DEU", compare = NULL) {
    q <- paste0("?page=", page, "&country=", country,
                if (!is.null(compare)) paste0("&compare=", compare) else "")
    loaded <- b$Page$loadEventFired(wait_ = FALSE)
    b$Page$navigate(paste0(base, "/", q), wait_ = FALSE)
    b$wait_for(loaded)
    wait_js("!!document.querySelector('#page') && document.querySelector('#page').innerHTML.length > 200")
  }
  no_output_error <- function() {
    length(ev("Array.from(document.querySelectorAll('.shiny-output-error')).map(e => e.textContent.trim()).filter(Boolean)")) == 0
  }

  b$set_viewport_size(width = 1400, height = 900)
  navigate("A1", "DEU", "FRA")
  check(wait_js("!!document.getElementById('ch_a1_stack') && !!echarts.getInstanceByDom(document.getElementById('ch_a1_stack'))"),
        "A1 chart is rendered")
  check(no_output_error(), "A1 has no Shiny output error")

  # ECharts tooltips are created on demand. Dispatching showTip avoids a fragile
  # pixel-coordinate hover while still exercising the production formatter.
  ev("(function(){var e=document.getElementById('ch_a1_stack'),i=e&&echarts.getInstanceByDom(e);if(i)i.dispatchAction({type:'showTip',seriesIndex:0,dataIndex:0});return true;})()")
  # ECharts does not assign a stable class to its HTML tooltip. Identify the visible,
  # pointer-events-none overlay inside this chart instead of relying on a private class.
  check(wait_js("Array.from(document.querySelectorAll('#ch_a1_stack div')).some(function(e){return e.style.pointerEvents==='none'&&e.offsetParent!==null&&/20[0-9]{2}/.test(e.textContent||'');})"),
        "chart tooltip includes a reference year")

  clear_downloads()
  ev("document.querySelector('.ptool[data-act=csv]').click()")
  csv <- wait_file("csv", 15)
  csv_ok <- !is.null(csv) && file.exists(csv) && file.info(csv)$size > 20 && length(readLines(csv, warn = FALSE)) > 1
  check(csv_ok, "CSV download exists and contains data rows")

  clear_downloads()
  ev("document.querySelector('.ptool[data-act=png]').click()")
  png <- wait_file("png", 15)
  png_magic <- if (!is.null(png)) readBin(png, "raw", 8) else raw(0)
  check(!is.null(png) && file.info(png)$size > 1000 &&
          identical(as.integer(png_magic), c(137L, 80L, 78L, 71L, 13L, 10L, 26L, 10L)),
        "PNG download has valid magic bytes and non-trivial size")

  # Server-side navigation and compare state.
  ev("document.querySelector('.nav-item[data-page=profile]').click()")
  check(wait_js("!!document.querySelector('#pf_grid') && document.querySelector('#pf_grid').innerHTML.length > 200"),
        "sidebar navigation opens Country Profile")
  ev("(function(){var s=document.getElementById('selCompare');s.value='FRA';s.dispatchEvent(new Event('change',{bubbles:true}));return true;})()")
  check(wait_js("location.search.indexOf('compare=FRA') >= 0 && !!document.querySelector('.pf-compare-banner.is-on')"),
        "compare country is applied and shown")

  clear_downloads()
  ev("document.querySelector('a.eag-dl').click()")
  pdf <- wait_file("pdf", 60)
  pdf_magic <- if (!is.null(pdf)) rawToChar(readBin(pdf, "raw", 4)) else ""
  check(!is.null(pdf) && file.info(pdf)$size > 30000 && identical(pdf_magic, "%PDF"),
        "country brief download is a real non-trivial PDF")

  ev("document.querySelector('.pf-card').click()")
  check(wait_js("location.search.indexOf('page=A1') >= 0 && !!document.getElementById('ch_a1_stack')"),
        "country-profile indicator cards navigate to their source page")

  # Mobile drawer: open, verify state, then navigate and verify it closes.
  b$set_viewport_size(width = 390, height = 844)
  navigate("A1", "DEU")
  ev("document.getElementById('btnMenu').click()")
  check(wait_js("document.body.classList.contains('nav-open')"), "mobile menu opens")
  ev("document.querySelector('.nav-item[data-page=about]').click()")
  check(wait_js("location.search.indexOf('page=about') >= 0 && !document.body.classList.contains('nav-open')"),
        "mobile menu navigation works and closes the drawer")

  if (length(failures)) {
    cat("FAILURES:\n", paste0(" - ", failures, collapse = "\n"), "\n", sep = "")
    stop(sprintf("%d browser assertion(s) failed", length(failures)), call. = FALSE)
  }
  cat("E2E OK\n")
  invisible(TRUE)
}
