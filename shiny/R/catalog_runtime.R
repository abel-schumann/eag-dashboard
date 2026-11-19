# A published generation couples one catalog to one complete snapshot. The worker
# builds elsewhere and atomically replaces active.json only after validation.
SNAP_ROOT <- file.path(APP_DIR, "data", "snapshot")
.generation_seen <- NULL

active_generation <- function() {
  if (nzchar(Sys.getenv("EAG_SNAPSHOT_DIR"))) return(Sys.getenv("EAG_SNAPSHOT_DIR"))
  pointer <- file.path(SNAP_ROOT, "active.json")
  if (!file.exists(pointer)) return(SNAP_ROOT)
  active <- jsonlite::fromJSON(pointer, simplifyVector = FALSE)$generation
  if (!is.character(active) || length(active) != 1 ||
      !grepl("^generation-[0-9A-Za-z-]+$", active)) stop("Invalid snapshot generation pointer")
  path <- file.path(SNAP_ROOT, active)
  if (!file.exists(file.path(path, "manifest.json")) || !file.exists(file.path(path, "catalog.json")))
    stop("The active snapshot generation is incomplete")
  path
}

load_active_catalog <- function(dir = active_generation()) {
  path <- Sys.getenv("EAG_CATALOG_FILE", file.path(dir, "catalog.json"))
  if (!file.exists(path)) path <- file.path(APP_DIR, "data", "catalog.json")
  jsonlite::fromJSON(path, simplifyVector = FALSE)
}

sync_snapshot_generation <- function() {
  # Inside with_snapshot_generation() the generation is bound for the whole render.
  if (.generation_pinned > 0L) return(invisible())
  dir <- active_generation()
  if (identical(dir, .generation_seen)) return(invisible())
  catalog <- load_active_catalog(dir)
  CATALOG <<- catalog; FLOWS <<- catalog$FLOWS; AREA_NAMES <<- catalog$AREA_NAMES
  SDMX_BASE <<- catalog$SDMX_BASE; AGENCY <<- catalog$AGENCY
  SNAP_DIR <<- dir
  SNAP_MANIFEST_FILE <<- file.path(dir, "manifest.json")
  SNAP_SUCCESS_FILE <<- file.path(dir, ".last_success")
  .generation_seen <<- dir
  if (exists(".memo")) rm(list = ls(.memo, all.names = TRUE), envir = .memo)
  invisible()
}

# Bind one generation for everything `expr` fetches, so a chart or profile built from
# several queries cannot straddle a publication. Shiny evaluates one output at a time
# per process, and nested calls (a render inside a reactive) share the outer binding.
.generation_pinned <- 0L
with_snapshot_generation <- function(expr) {
  sync_snapshot_generation()
  .generation_pinned <<- .generation_pinned + 1L
  on.exit(.generation_pinned <<- .generation_pinned - 1L, add = TRUE)
  force(expr)
}

# Published generations are kept briefly so a render that bound the previous one can
# finish; anything older (and any staging directory a crashed worker left) is removed.
prune_snapshot_generations <- function(keep_previous = 1L) {
  pointer <- file.path(SNAP_ROOT, "active.json")
  active <- if (file.exists(pointer))
    tryCatch(jsonlite::fromJSON(pointer, simplifyVector = FALSE)$generation, error = function(e) NULL)
  if (!is.character(active) || length(active) != 1) return(invisible(character()))
  dirs <- list.files(SNAP_ROOT, pattern = "^generation-", full.names = TRUE)
  dirs <- dirs[dir.exists(dirs) & basename(dirs) != active]
  if (!length(dirs)) return(invisible(character()))
  complete <- file.exists(file.path(dirs, ".last_success"))
  recent <- dirs[complete][order(file.mtime(dirs[complete]), decreasing = TRUE)]
  drop <- setdiff(dirs, head(recent, keep_previous))
  unlink(drop, recursive = TRUE, force = TRUE)
  invisible(drop)
}
