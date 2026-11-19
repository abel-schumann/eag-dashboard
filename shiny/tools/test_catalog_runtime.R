# Offline checks of publication, catalog binding and invalid-filter rejection.
options(eag.no_refresh = TRUE)
source("global.R")
original_app <- APP_DIR
APP_DIR <- tempfile("eag-generation-test-")
dir.create(file.path(APP_DIR, "data"), recursive = TRUE)
file.copy(file.path(original_app, "data", "catalog.json"), file.path(APP_DIR, "data", "catalog.json"))
source(file.path(original_app, "R", "catalog_runtime.R"))
dir.create(SNAP_ROOT)
stopifnot(identical(active_generation(), SNAP_ROOT))
old_catalog <- load_active_catalog()
candidate <- file.path(SNAP_ROOT, "generation-20260907-test")
dir.create(candidate)
new_catalog <- old_catalog
new_catalog$FLOWS$attainment$version <- "99.0"
.write_json_atomic(new_catalog, file.path(candidate, "catalog.json"))
stopifnot(identical(load_active_catalog(), old_catalog))
.write_json_atomic(list(generation = basename(candidate)), file.path(SNAP_ROOT, "active.json"))
stopifnot(inherits(try(active_generation(), silent = TRUE), "try-error"))
.write_json_atomic(list(count = 1), file.path(candidate, "manifest.json"))
sync_snapshot_generation()
stopifnot(identical(FLOWS$attainment$version, "99.0"), identical(SNAP_DIR, candidate))
stopifnot(grepl(",99.0/", sdmx_query_url("attainment"), fixed = TRUE))
stopifnot(inherits(try(build_key("attainment", list(AGE = "INVALID")), silent = TRUE), "try-error"))
stopifnot(inherits(try(build_key("attainment", list(UNKNOWN = "_T")), silent = TRUE), "try-error"))
# Publication between pointer reads must not pair one generation's data with
# another generation's catalog. The sync operation must resolve the pointer once.
next_candidate <- file.path(SNAP_ROOT, "generation-20260907-next")
dir.create(next_candidate)
next_catalog <- new_catalog
next_catalog$FLOWS$attainment$version <- "100.0"
.write_json_atomic(next_catalog, file.path(next_candidate, "catalog.json"))
.write_json_atomic(list(count = 1), file.path(next_candidate, "manifest.json"))
resolve_generation <- active_generation
pointer_reads <- 0L
active_generation <- function() {
  pointer_reads <<- pointer_reads + 1L
  if (pointer_reads == 1L) candidate else next_candidate
}
.generation_seen <- NULL
sync_snapshot_generation()
stopifnot(pointer_reads == 1L, identical(SNAP_DIR, candidate),
          identical(FLOWS$attainment$version, "99.0"))
active_generation <- resolve_generation
# A render bound with with_snapshot_generation() must read every query from one
# generation even if the worker publishes part-way through; the next render switches.
.write_json_atomic(list(generation = basename(candidate)), file.path(SNAP_ROOT, "active.json"))
.generation_seen <- NULL
seen <- with_snapshot_generation({
  first <- SNAP_DIR
  .write_json_atomic(list(generation = basename(next_candidate)), file.path(SNAP_ROOT, "active.json"))
  sync_snapshot_generation()                       # what fetch_data() calls per query
  inner <- with_snapshot_generation(SNAP_DIR)       # nested renders share the outer binding
  c(first, SNAP_DIR, inner, FLOWS$attainment$version)
})
stopifnot(identical(seen, c(candidate, candidate, candidate, "99.0")), .generation_pinned == 0L)
sync_snapshot_generation()
stopifnot(identical(SNAP_DIR, next_candidate), identical(FLOWS$attainment$version, "100.0"))
try(with_snapshot_generation(stop("render error")), silent = TRUE)
stopifnot(.generation_pinned == 0L)
# Pruning keeps the active generation and the newest complete previous one, and
# removes older generations plus incomplete leftovers.
old_gen <- file.path(SNAP_ROOT, "generation-20260101-old")
leftover <- file.path(SNAP_ROOT, "generation-20260102-leftover")
dir.create(old_gen); dir.create(leftover)
for (g in c(old_gen, candidate)) writeLines("ok", file.path(g, ".last_success"))
invisible(Sys.setFileTime(old_gen, Sys.time() - 86400))
prune_snapshot_generations()
stopifnot(dir.exists(next_candidate), dir.exists(candidate), !dir.exists(old_gen), !dir.exists(leftover))
.write_json_atomic(list(generation = "../outside"), file.path(SNAP_ROOT, "active.json"))
stopifnot(inherits(try(active_generation(), silent = TRUE), "try-error"))
cat("CATALOG GENERATION CONTRACTS OK\n")
