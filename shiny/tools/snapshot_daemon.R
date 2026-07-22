# Dedicated snapshot worker for simple Docker deployments. It runs immediately, then
# once per day. Kubernetes/systemd/cron deployments can call snapshot_job.R directly.
script_arg <- grep("--file=", commandArgs(FALSE), value = TRUE)[1]
APP_DIR <- normalizePath(file.path(dirname(sub("--file=", "", script_arg)), ".."), winslash = "/")
job <- file.path(APP_DIR, "tools", "snapshot_job.R")
daily <- suppressWarnings(as.numeric(Sys.getenv("EAG_SNAPSHOT_INTERVAL_SECONDS", "86400")))
if (!is.finite(daily) || daily < 3600) daily <- 86400

repeat {
  status <- system2(file.path(R.home("bin"), "Rscript"), shQuote(job), wait = TRUE)
  if (is.null(status)) status <- 0L
  Sys.sleep(if (status == 0L) daily else 3600)
}
