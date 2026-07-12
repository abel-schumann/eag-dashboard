dl <- file.path(tempdir(), "eagdl"); dir.create(dl, showWarnings = FALSE)
unlink(list.files(dl, full.names = TRUE))
b <- chromote::ChromoteSession$new()
b$Browser$setDownloadBehavior(behavior = "allow", downloadPath = normalizePath(dl))
ev <- function(js) b$Runtime$evaluate(js, returnByValue = TRUE)$result$value
wait_file <- function(ext, timeout = 30) {
  pat <- paste0("[.]", ext, "$")
  for (i in seq_len(timeout * 2)) {
    f <- list.files(dl, pattern = pat, full.names = TRUE)
    if (length(f)) return(f[[1]])
    Sys.sleep(0.5)
  }
  NULL
}

b$Page$navigate("http://127.0.0.1:7788/?page=A1&country=DEU&compare=FRA")
b$Page$loadEventFired(); Sys.sleep(8)

ev("document.querySelector('.ptool[data-act=csv]').click()")
f <- wait_file("csv", 10)
if (!is.null(f)) {
  txt <- readLines(f, n = 3, warn = FALSE)
  cat("CSV CLICK: got", basename(f), "->", txt[2], "\n")
} else cat("CSV CLICK: NO FILE\n")

ev("document.querySelector('.ptool[data-act=png]').click()")
f <- wait_file("png", 10)
if (!is.null(f)) {
  magic <- readBin(f, "raw", 8)
  cat("PNG CLICK: got", basename(f), "size", file.info(f)$size,
      "magic ok:", identical(magic[2:4], charToRaw("PNG")), "\n")
} else cat("PNG CLICK: NO FILE\n")

b$Page$navigate("http://127.0.0.1:7788/?page=profile&country=DEU&compare=FRA")
b$Page$loadEventFired(); Sys.sleep(10)
cat("brief link visible:", ev("(function(){var a=document.querySelector('a.eag-dl');if(!a)return 'MISSING';var r=a.getBoundingClientRect();return r.width>120&&r.height>20?'yes ('+Math.round(r.width)+'x'+Math.round(r.height)+')':'too small';})()"), "\n")
b$set_viewport_size(width = 1400, height = 700)
b$screenshot("tools/shot_profilehead.png")
ev("document.querySelector('a.eag-dl').click()")
f <- wait_file("pdf", 45)
if (!is.null(f)) {
  magic <- rawToChar(readBin(f, "raw", 4))
  cat("BRIEF CLICK: got", basename(f), "size", file.info(f)$size, "magic:", magic, "\n")
} else cat("BRIEF CLICK: NO FILE\n")
b$close()
