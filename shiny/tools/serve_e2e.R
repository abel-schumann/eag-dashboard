# Start the app for the offline browser test job. The application-level fixture hook
# provides deterministic rows and is evaluated before snapshot/network access.
args <- commandArgs(trailingOnly = TRUE)
port <- if (length(args)) as.integer(args[[1]]) else 7788
options(eag.no_refresh = TRUE, eag.test_fixtures = TRUE)
Sys.setenv(EAG_TEST_FIXTURES = "true", EAG_SNAPSHOT_READ_ONLY = "true")
shiny::runApp(".", port = port, launch.browser = FALSE, quiet = TRUE)
