# AGENTS.md

This file provides guidance to Codex (Codex.ai/code) when working with code in this repository.
Shared project notes — SDMX knowledge, conventions, how to run and test — are in
[`CLAUDE.md`](CLAUDE.md); read it and `shiny/README.md` first.

## Commit and data policy

- Commit each completed, clearly defined task separately after its relevant checks.
  Keep commits small; do not accumulate unrelated changes into a final catch-all commit.
- Dashboard indicators, profile values, and exports must use OECD-published observations
  unchanged. Do not calculate ratios, sums, complements, rankings, scores, or substitute
  cross-country means. Replace unsupported measures with a relevant published indicator
  and update its title, unit, denominator and source together.
- Refresh Shiny metadata with `python shiny/tools/update_catalog.py`. The production
  worker checks current metadata weekly and publishes a complete catalog/snapshot generation.
  Keep version-specific keys; never combine an old dimension order with a new version.

## What this is

A dashboard for the OECD's *Education at a Glance* (EAG): the **R Shiny app in `shiny/`**
is the only edition and all development happens there. It is offline-first (data snapshot
under `shiny/data/snapshot/`, refreshed weekly by a separate worker) with echarts4r charts.
The old static JS edition has been removed from the working tree (see "Recovering the JS
edition" in `CLAUDE.md`).

- R 4.6.1 is what CI and production use; local installs vary. Multi-line inline
  `Rscript -e` has segfaulted on this setup — use script files.
- Keep queries **country-independent** (fetch all areas, filter in R) so the snapshot
  covers every country.
- Run from `shiny/`: `Rscript install.R`, then `Rscript -e 'shiny::runApp(".", port = 8100)'`.
  Tests are `shiny/tools/test_*.R`; the list CI runs is in `.github/workflows/ci.yml`.

## Repo layout note

The git repository root is this directory (`eag-dashboard`). `.Codex/` is gitignored.
PowerShell 5.1 mangles multi-line `git commit -m` with embedded quotes — commit via the
Bash tool with a heredoc.
