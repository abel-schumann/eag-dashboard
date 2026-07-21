# Strict browser regression entry point. The app must already be running; CI uses
# serve_e2e.R after seeding the offline fixture.
args <- commandArgs(trailingOnly = TRUE)
base <- if (length(args)) args[[1]] else "http://127.0.0.1:7788"
source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(FALSE), value = TRUE)[1])),
                 "e2e_runner.R"), local = TRUE)
run_e2e(base)
