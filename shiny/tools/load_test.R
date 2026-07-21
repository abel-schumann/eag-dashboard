# Record or analyse a Shiny load-test session.
#
# Record interactively:
#   Rscript tools/load_test.R record https://host/eag recording.log
# Replay with shinycannon (install separately):
#   shinycannon recording.log https://host/eag --workers 5 --loaded-duration-minutes 2 --output-dir run1
# Analyse results:
#   Rscript tools/load_test.R report run1 run1.html

args <- commandArgs(trailingOnly = TRUE)
mode <- if (length(args)) args[[1]] else "help"
if (!requireNamespace("shinyloadtest", quietly = TRUE))
  stop("Install the optional load-test dependency with install.packages('shinyloadtest')")

if (identical(mode, "record")) {
  if (length(args) < 3) stop("usage: load_test.R record APP_URL [recording.log]")
  shinyloadtest::record_session(args[[2]], output_file = if (length(args) >= 3) args[[3]] else "recording.log")
} else if (identical(mode, "report")) {
  if (length(args) < 3) stop("usage: load_test.R report RUN_DIR [report.html]")
  results <- shinyloadtest::load_runs(args[[2]])
  shinyloadtest::shinyloadtest_report(results, if (length(args) >= 3) args[[3]] else "load-test-report.html")
} else {
  cat("record APP_URL [recording.log] | report RUN_DIR [report.html]\n")
}
