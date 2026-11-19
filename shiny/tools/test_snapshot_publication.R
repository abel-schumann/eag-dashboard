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
write_snapshot_health <- function(...) invisible(NULL)
sync_snapshot_generation <- function() invisible(NULL)
Sys.which <- function(...) "python"
fail_at <- "metadata"
system2 <- function(command, args, ...) {
  stage <- Sys.getenv("EAG_SNAPSHOT_DIR")
  if (any(grepl("update_catalog.py", args, fixed = TRUE)))
    return(if (fail_at == "metadata") 1L else 0L)
  if (any(grepl("build_snapshot.R", args, fixed = TRUE))) {
    .write_json_atomic(list(queries = list("query.rds")), file.path(stage, "manifest.json"))
    return(0L)
  }
  if (fail_at == "refresh") return(1L)
  writeLines("complete", file.path(stage, ".last_success"))
  0L
}
pointer <- file.path(task_root, "active.json")
.write_json_atomic(list(generation = "generation-previous"), pointer)
before <- readLines(pointer)
stopifnot(inherits(try(run_job(), silent = TRUE), "try-error"), identical(readLines(pointer), before))
fail_at <- "refresh"
stopifnot(run_job() == 1L, identical(readLines(pointer), before))
fail_at <- "none"
stopifnot(run_job() == 0L, !identical(readLines(pointer), before))
stopifnot(!dir.exists(SNAP_LOCK_DIR), !nzchar(Sys.getenv("EAG_SNAPSHOT_DIR")))
cat("SNAPSHOT PUBLICATION CONTRACTS OK\n")
