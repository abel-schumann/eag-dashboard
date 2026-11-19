# Data integrity and branch integration — 7 September 2026

## Branch integration

These changes are committed in focused tasks on `codex/shiny-production-hardening`,
starting from `60b706f`. A successful `git fetch origin` on 7 September confirmed
that the local and remote production-hardening branches matched before committing.
Earlier integration experiments under `.verify/` are local verification artifacts;
their commits are not part of this branch's history. Publication uses a normal
push of the production-hardening branch and does not update main.

## OECD metadata

Checked all 59 catalogued flows against
[OECD's current dataflow listing](https://sdmx.oecd.org/public/rest/dataflow/OECD.EDU.IMEP/all/latest?references=none),
then regenerated every flow's exact referenced DSD, code constraints and labels.

26 versions were outdated:

- 17 student flows and four personnel flows: 1.0 → 1.1.
- Per-student expenditure, funding sources, government expenditure share, staff
  expenditure and current/capital expenditure: 3.1 → 3.2.

Same-version content constraints also changed. Funding queries now pin
`Q_SHEET=SOURCE`; the old `_Z` code is absent in 3.2.

The production weekly worker now checks current metadata and builds a separate
snapshot generation. It publishes a single active-generation pointer only after
the build and full refresh succeed. Existing readers retain the previous catalog
and snapshot on failure. The app adopts the new generation on its next data request.
Invalid filter codes and unknown dimensions fail instead of becoming wildcards.
Rendered source downloads remain tied to their original generation.

## Published-observation replacements

Scope: the active Shiny dashboard, including the overview, country profile, PDF
content, chart inputs and exports. The archived JS editions remain historical references.

| Previous dashboard calculation | Published replacement |
| --- | --- |
| A4: sum of two income bands above 150% of median | Share above twice median earnings (`earn_distr`, `MIGT_200`) |
| B2: vocational enrolment divided by total enrolment | Published distribution of vocational students across levels (`vet_dist`) |
| B2: school-only share calculated as a complement | Published combined school-and-work-based share (`vet_share`) |
| B5: estimated, normalized outbound destination distribution | Published origin shares of each host's mobile tertiary students (`mobile_origin`), with host denominator clearly labelled |
| C1: staff/current expenditure ratio | Published staff compensation in USD PPP (`exp_staff`) |
| C1: normalized current/capital split | Published current and capital amounts, shown separately (`exp_cur_cap`) |
| Profile: calculated VET share, ranks, z-scores, quartiles and fallback means | Published VET programme share, direct indicator values, dated OECD observations and descriptive text |
| D5: sum of reported subject shares in the caption | Reference year of published subject shares |

OECD-published percentages, ratios, indices and aggregates are retained unchanged.
Selection, sorting, formatting, year alignment and chart geometry are permitted;
new indicator calculations are prohibited in AGENTS.md and the porting guide.

## Verification and limits

Passed:

- All 25 pages boot and render their UI.
- Every toggle combination preserves source values at the chart boundary:
  **451 unique country-independent queries**, using deterministic irregular fixtures.
- Static literal-flow/dimension/code audit.
- Published-data semantics, tooltip years, chart factories, accessibility,
  country exclusions, territorial notices and chart-source checks.
- Metadata parser and exact-DSD tests.
- Catalog-generation validation, atomic-publication failure/success cases,
  snapshot store tests and rejection of invalid filter codes.
- A publication-race regression verifies that generation synchronization resolves
  the active pointer once and loads the catalog from that same snapshot directory.
- Profile HTML/PDF-content assertions.
- **33 live queries** covering all replacement indicators and funding filters:
  each returned numeric OECD observations.

The subsequent full live audit was rate-limited (HTTP 429) after 29 exact queries
had been validated through nine dataflow batches. Three 90-second cooldowns did
not clear the limit. Remaining live queries are **not verified**. Cached raw CSVs
and the partial report are in
`.verify/data-integrity-work/shiny/live-query-audit/`.
Resume with:

```powershell
cd .verify/data-integrity-work/shiny
python tools/audit_live_queries.py --batch
```

The browser/PDF binary test could not run: Windows application control blocked
the processx supervisor, and a separate Chrome endpoint did not become reachable.
Docker and remote CI were not run. The existing local snapshot has not been fully
rebuilt against the new catalog; run the snapshot worker after restoring network
availability. These limitations are not passing checks.
