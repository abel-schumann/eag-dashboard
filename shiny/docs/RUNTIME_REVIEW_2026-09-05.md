# R Shiny runtime review — 5 September 2026

Reviewed the previous session's uncommitted changes using R 4.6.1, the installed
Shiny/echarts4r packages, Chromium, and the real local OECD snapshot. The app runs
at http://127.0.0.1:3841 with snapshot read-only mode enabled.

## Problems found and corrected

- Windows inherited the unsupported Unix locale name `C.UTF-8`, leaving R in the
  C locale. This corrupted Unicode module text and profile rendering. The app now
  selects a Windows UTF-8 character locale when necessary and explicitly sources
  its modules as UTF-8. The boot test checks the resulting Unicode text.
- The overview colour-update message serialised a named R vector as a JSON object.
  The JavaScript handler expected an array, preventing chart rendering and updates.
  The message now sends an unnamed vector. Browser tests verify recolouring,
  preservation of the ECharts instance/canvas, and working source links.
- Units containing apostrophes, such as `% of men's earnings`, broke generated
  tooltip JavaScript and prevented equity charts from rendering. Unit strings now
  use JSON encoding. All five equity charts and the tooltip text pass browser tests.
- The field-of-study buttons overflowed the page. Toggle groups now wrap within
  the available width; a browser assertion checks the desktop page width.
- Profile comparison values wrapped at spaces and competed with rank chips. Values
  stay together, and rank chips occupy their own grid row. Desktop screenshots
  confirm legible values, years, country names and ranks.
- Two outdated regression assertions still expected the former daily freshness
  threshold and B4 wording. They now check the weekly deadline/grace period and
  shared field/education-level controls.

## Validation

Passing checks: `test_boot.R`, `test_charts.R`, `test_improvements.R`,
`test_value.R`, `test_data_contracts.R`, `test_tooltip_years.R`,
`test_accessibility.R`, `test_requested_changes.R`, `test_chart_updates.js`,
JavaScript syntax checking, and `git diff --check`.

The expanded `click_test.R` suite passes against the real snapshot: overview
recolouring, source links, attainment and equity charts, tooltip years/text, CSV,
PNG and PDF downloads, profile/card navigation, comparison state, field-selector
width and mobile navigation.

The country brief contains a valid four-page PDF. Every page was rendered to PNG
and visually inspected; no clipped content or overlapping text was found. Item 36
in `changes.md` is now verified. The existing brief is not a newly designed report.

Default-view browser checks passed on all 25 pages: all 77 charts rendered, the
profile showed 12 cards, and no Shiny output errors remained. This does not certify every
combination of filters or every country's data. Local evidence is retained under
`.verify/semantic_audit/`: `runtime-review.json`, `review-*.png`, `country-brief.pdf`,
`brief-page-*.png`, `snapshot-coverage.json`, and `snapshot-build.log`.

## Coverage completed on 6 September 2026

After the OECD rate limit recovered, all 143 outstanding B4 responses were added.
The final build reported `BUILD CLEAN`: the current manifest contains 455 readable
responses, matches the query contract, and has no orphaned entries. Seven obsolete
responses were pruned. The previously added overview NEET trend (1,142 rows) and
lower-secondary instruction time by subject (918 rows) also work offline.

B4 now has all 200 required exact query responses:

| Education level | Stored / required |
| --- | --- |
| All tertiary | 40 / 40 |
| Short-cycle tertiary | 40 / 40 |
| Bachelor's | 40 / 40 |
| Master's | 40 / 40 |
| Doctoral | 40 / 40 |

Of these responses, 190 contain observations and 10 are empty (the short-cycle
women's shares). All 200 passed checks for query identity, schema, pinned
dimensions and unique country/year observations. The final 85 responses were
derived from nine country-independent OECD queries combining fields; original CSV
columns, labels, flags and values were retained, with the batch URL recorded as
`source_url` in each derived response.

This completed query coverage; it was not a full data refresh. Older cached
responses and the original full-refresh success date remain unchanged. The health
status is therefore still `stale`, accurately reflecting data freshness.

The retry code now enforces at least 90 seconds of cooldown after HTTP 429,
increasing on repeated failures even when OECD sends `Retry-After: 0`.

The browser checks exposed an empty-chart defect: `e_charts()` supplied a lone
y-axis without a complete coordinate system. ECharts rejected that configuration
and blocked subsequent chart updates, leaving earlier bars visible. Empty chart
factories now remove the unused axis and display "No data". The chart regression
test passes, and 20 browser comparisons (two fields, five education levels, both
B4 panels) match the stored observations, including empty-to-populated changes.

Two OECD source observations exceed 100%: Israel, 2024, all-tertiary women's shares
for F01 (104.749780989926) and F09 (147.70726034225). These were already present in
the source responses; they were retained unchanged and recorded for review in
`.verify/semantic_audit/b4-source-anomalies.csv`. This audit does not certify those
source values as valid percentages.

Completion evidence is in `.verify/semantic_audit/`: `snapshot-build.log`,
`snapshot-coverage.json`, `batch-topup.log`, `b4-variant-checks.json` and
`b4-completed.png`.

Items 27 (verified 2026 publication/technical-note references) and 43 (Figma design
reference) were not resolved by this runtime review.
