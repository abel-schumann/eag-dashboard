# Dedicated snapshot worker for simple Docker deployments. It runs immediately, then
# once per week. Kubernetes/systemd/cron deployments can call snapshot_job.R directly.
script_arg <- grep("--file=", commandArgs(FALSE), value = TRUE)[1]
APP_DIR <- normalizePath(file.path(dirname(sub("--file=", "", script_arg)), ".."), winslash = "/")
job <- file.path(APP_DIR, "tools", "snapshot_job.R")
interval <- suppressWarnings(as.numeric(Sys.getenv("EAG_SNAPSHOT_INTERVAL_SECONDS", "604800")))
if (!is.finite(interval) || interval < 604800) interval <- 604800

snapshot_wait_seconds <- function(last_success, interval, now = Sys.time()) {
  age <- as.numeric(difftime(now, last_success, units = "secs"))
  if (!is.finite(age)) return(interval)
  max(60, interval - age)
}

repeat {
  status <- system2(file.path(R.home("bin"), "Rscript"), shQuote(job), wait = TRUE)
  if (is.null(status)) status <- 0L
  root <- file.path(APP_DIR, "data", "snapshot")
  pointer <- file.path(root, "active.json")
  active <- if (file.exists(pointer)) tryCatch(
    jsonlite::fromJSON(pointer)$generation, error = function(e) NULL) else NULL
  marker <- file.path(if (is.null(active)) root else file.path(root, active), ".last_success")
  # After a restart the job may be a no-op. Wait only until the existing snapshot
  # is due, rather than delaying it by another full week.
  delay <- if (status == 0L) snapshot_wait_seconds(file.mtime(marker), interval) else 3600
  Sys.sleep(delay)
}
