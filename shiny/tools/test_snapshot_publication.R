# Test the actual worker control flow with simulated subprocess outcomes.
options(eag.no_refresh = TRUE)
source("global.R")
for (expr in parse("tools/snapshot_job.R")) {
  if (is.call(expr) && identical(expr[[1]], as.name("<-")) &&
      identical(expr[[2]], as.name("run_job"))) eval(expr)
}
task_root <- tempfile("eag-publication-")
dir.create(task_root)
SNAP_ROOT <- task_root; SNAP_DIR <- task_root
SNAP_LOCK_DIR <- file.path(task_root, ".worker.lock")
SNAP_MANIFEST_FILE <- file.path(task_root, "manifest.json")
.snapshot_files <- function() character()
snapshot_status <- function(...) list(entries = 1L, readable = 1L,
  contract_current = FALSE, success_age_hours = 999)
health <- list()
real_write_snapshot_health <- write_snapshot_health
write_snapshot_health <- function(state = NULL, message = NULL, failures = NULL) {
  health[[length(health) + 1]] <<- list(state = state, message = message)
  invisible(NULL)
}
sync_snapshot_generation <- function() invisible(NULL)
Sys.which <- function(...) "python"
fail_at <- "metadata"
retained <- list()
staging_flag <- character()
system2 <- function(command, args, ...) {
  stage <- Sys.getenv("EAG_SNAPSHOT_DIR")
  if (any(grepl("update_catalog.py", args, fixed = TRUE)))
    return(if (fail_at == "metadata") 1L else 0L)
  staging_flag <<- c(staging_flag, Sys.getenv("EAG_SNAPSHOT_STAGING"))
  if (any(grepl("build_snapshot.R", args, fixed = TRUE))) {
    .write_json_atomic(list(queries = list("query.rds"), retained_previous = retained),
                       file.path(stage, "manifest.json"))
    return(0L)
  }
  if (fail_at == "refresh") return(1L)
  writeLines("complete", file.path(stage, ".last_success"))
  0L
}
generations <- function() list.files(task_root, pattern = "^generation-")
ok <- TRUE
chk <- function(what, cond) {
  cat(sprintf("  %-62s %s\n", what, if (isTRUE(cond)) "PASS" else "FAIL"))
  if (!isTRUE(cond)) ok <<- FALSE
}

pointer <- file.path(task_root, "active.json")
.write_json_atomic(list(generation = "generation-previous"), pointer)
before <- readLines(pointer)
chk("metadata failure raises and keeps the pointer",
    inherits(try(run_job(), silent = TRUE), "try-error") && identical(readLines(pointer), before))
chk("metadata failure leaves no staging copy", !length(generations()))
fail_at <- "refresh"
chk("refresh failure returns 1 and keeps the pointer",
    run_job() == 1L && identical(readLines(pointer), before))
chk("refresh failure leaves no staging copy", !length(generations()))
chk("progress health keeps the served generation's inferred status",
    !is.null(health[[1]]$message) && is.null(health[[1]]$state))
chk("build/refresh subprocesses run with EAG_SNAPSHOT_STAGING",
    length(staging_flag) > 0 && all(staging_flag == "true"))

fail_at <- "none"
chk("successful run publishes a new pointer", run_job() == 0L && !identical(readLines(pointer), before))
active <- jsonlite::fromJSON(pointer)$generation
chk("published generation exists", dir.exists(file.path(task_root, active)))
chk("clean publication reports ready", identical(health[[length(health)]]$state, "ready"))
retained <- list("q_a.rds")
for (i in 1:2) run_job()
active <- jsonlite::fromJSON(pointer)$generation
chk("old generations are pruned (active + one previous)",
    length(generations()) == 2 && active %in% generations())
chk("retained-previous entries report degraded",
    identical(health[[length(health)]]$state, "degraded") &&
      grepl("kept their previous data", health[[length(health)]]$message))
chk("lock and staging env are released",
    !dir.exists(SNAP_LOCK_DIR) && !nzchar(Sys.getenv("EAG_SNAPSHOT_DIR")) &&
      !nzchar(Sys.getenv("EAG_SNAPSHOT_STAGING")))

Sys.setenv(EAG_SNAPSHOT_STAGING = "true")
tmp_health <- tempfile(fileext = ".json")
SNAP_HEALTH_FILE <- tmp_health
real_write_snapshot_health("building", "staging must not publish health")
Sys.unsetenv("EAG_SNAPSHOT_STAGING")
chk("write_snapshot_health is a no-op inside a staging build", !file.exists(tmp_health))

if (!ok) stop("SNAPSHOT PUBLICATION CONTRACTS FAILED")
cat("SNAPSHOT PUBLICATION CONTRACTS OK\n")
