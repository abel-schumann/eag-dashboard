# EAG dashboard data and label audit — 5 September 2026

## Implementation follow-up — 5 September 2026

The confirmed dashboard errors below have now been corrected in the Shiny edition. The original findings are preserved as historical evidence, not a description of the corrected working tree.

- A1/A2, B3, C2–C5 and D2 stacks now use complete same-year components. Published percentages are never renormalised: 100% distributions whose totals differ by more than 0.2 percentage points are omitted, with explanatory panel notes. Invalid funding shares are excluded from shaping; raw source downloads are preserved. A4 income-band sums also use common-year components and retain legitimate zeros.
- D5 includes compulsory flexible-timetable, school-chosen and student-chosen categories and uses a 100% axis. Italy and Portugal's saved 2025 compulsory subject shares now both total 100%.
- B5 outbound estimates require complete tertiary-level coverage for each host-year. Only an explicit included-elsewhere (`K`) flag can replace a missing component contribution with zero; genuinely missing/absent counts exclude that host-year. All destinations use the year with the most complete reporting hosts (latest on a tie), with the coverage limitation stated in the panel. The estimate is not a global outbound total. Origin views choose the latest country-breakdown year, ignoring newer regional-only totals.
- Corrected B4's gender-by-level/country title, levels 3–4 attainment labels, entry-age and starting-age scope, VET/repeater wording, FTE/full-time qualifications, funding-transfer scope, and mobile/homecoming denominators. Field comparisons no longer backfill individual older fields, and A5 no longer silently substitutes OECD for an unavailable selected country.
- Profile ranks explicitly refer to reporting countries rather than OECD members. Each comparison value and OECD benchmark carries its own reference year; sparklines align calendar years. Fixed the GDP navigation target and statutory-pay description. Fixed Unicode truncation in exported HTML/PDF briefs, discovered during regression testing.
- Source details show effective default/singleton filters and genuine wildcards. The profile now declares its complete snapshot query contract outside tolerant UI error handling. Snapshot manifests are tied to the application query contract so changed code triggers coverage rebuilding. Top-ups and annual URL rollover no longer imply a fresh download of old responses.
- Fetched the missing all-country profile funding query and rebuilt the manifest: all 256 expected entries are readable, with no orphans. One obsolete, reproducible API cache entry was removed by the normal builder; it can be fetched again from OECD. Existing cached bodies otherwise remain unchanged.

Verification: 39 offline semantic contracts pass; boot, chart, resilience/snapshot, provenance/brief (including PDF), reference-year and accessibility checks pass. Re-execution covers 256 queries, 189 chart/stat/profile configurations and 500 country-specific views. No remaining query/filter, mixed-year-stack, aggregate-additivity or execution errors were found in this coverage. Browser discovery returned no available browsers, so interactive screenshots/layout verification was not completed.

Limits: upstream source anomalies are excluded, not corrected at OECD. This is not a full live refresh: most cached responses still date from 21 July 2026, and health correctly remains `stale` after the coverage top-up. No deployed server was changed or certified; archived JS editions, the supplied matrices and generated catalog were not edited.

## Original audit findings (before implementation)

The audited Shiny edition was **not yet semantically clean**. Several earlier fixes were present and correct, but some labels still described a different population or breakdown, several distributions combined incompatible observations, and some invalid source percentages were displayed without validation.

This was an audit: application code, the catalog, the supplied workbooks and the application snapshot were not changed. Findings below describe the checkout at `ff19ffa`. The archived JavaScript editions were outside the audit scope.

## Coverage and evidence

- Reviewed all 22 indicator pages, Overview, Country Profile/brief calculations, About, and the shared query/shaping/chart/provenance helpers.
- Executed the actual page expressions with every relevant toggle combination: **256 distinct queries, 55 flows, 189 chart/stat/profile views**. Inspected the all-country responses, including units, explicit filters, duplicate area/year observations and stacked-chart components.
- Also executed **500 country-specific field, mobility and instruction-time views**, covering the 50 selectable countries. Missing-data outcomes were retained rather than treated as successful charts.
- Read the four supplied `.xlsm` files as Excel XML, without executing macros or modifying them. Checked the Matrix, Dataflows and relevant codelist cells against query semantics. The workbooks are supporting metadata, not infallible current content constraints: they include different vintages, renamed instruction-time flows, and some contradictory prose. For example, the LSO workbook's `CL_ATTAINMENT_LEV!E37` correctly labels `ISCED11A_3_4`, while its adjacent description is inconsistent.
- The existing literal-code audit passed. The expanded execution audit found **no invalid resolved filter codes, explicit-filter/response mismatches, or ambiguous multi-series input passed to `latest_by_area()`**. Intentional field/origin/education-level breakdowns are handled separately by the page code.
- The existing `tools/test_data_contracts.R` passed all **15** checks for VET and outbound-mobility helpers. Those tests do not cover all of the semantic issues below.
- Made three paced, all-area, read-only OECD requests. All returned HTTP 200. They confirmed the Swiss funding anomaly, the non-additive institution averages, and the availability of the missing profile funding data.

The local snapshot bodies were saved on **21 July 2026**; its stored health document also reports that date. This review therefore combines a complete local query audit with targeted live verification, not a fresh download of all 55 flows or verification of a deployed server. Chart calculations were inspected directly; browser screenshots and exported PDF layout were not part of this audit.

## Findings requiring correction

### 1. D5 excludes most of the compulsory curriculum for some countries

**Location:** `R/pages/chapterD.R:446`, especially the exclusion list at line 459.

`ch_d5_subj` claims to show instruction time by subject as a percentage of compulsory instruction time, but discards `FXTM`, `OSTU` and `OSCH` together with non-compulsory time. The first three are **parts of the compulsory curriculum**.

The NESLI workbook explicitly places these codes under `COMPUL` in `CL_SUBJ_TYPE!B29:B31` and defines them in `F29:F31`. OECD's published [instruction-time definitions](https://www.oecd.org/en/publications/education-at-a-glance-2025_1c0d9c79-en/full-report/how-much-time-do-students-spend-in-the-classroom_5ae440db.html) independently confirm this.

Concrete saved-data examples:

| Country, year | Valid compulsory time discarded | Time left in the chart |
|---|---:|---:|
| Italy, 2025 | Flexible timetable: 89.92806% | 10.07194% |
| Portugal, 2025 | Flexible timetable: 52.16615%; school-chosen subjects: 4.19045% | 43.64340% |

**Recommended correction:** retain compulsory flexible categories with their proper labels; exclude `NCOMPUL`. Increase/remove the chart's 50% maximum so Italy's flexible-time bar can be displayed fully. Distinguish missing/included-in-another-category flags from zeros.

### 2. Attainment and funding stacks combine different years within one country

**Locations:** `R/pages/chapterA.R:70`; `R/pages/chapterC.R:182`, `262`, `339`, `414`.

Each component independently selects its latest nonmissing observation. That is acceptable for explicitly dated comparisons, but does not produce a coherent distribution when the components belong to different years.

For Peru, A1's default 25–64 total-population stack contains:

| Component | Value | Year |
|---|---:|---:|
| Below upper secondary | 60.7233% | 2024 |
| Upper secondary or post-secondary non-tertiary | 31.3167% | 2023 |
| Tertiary | 39.2767% | 2024 |
| **Displayed sum** | **131.3167%** | **Mixed** |

All six age/sex variants of this Peruvian stack mix years. Funding examples include Croatia's C5 stack combining 2022 and 2018, and Ireland's C3/C4 stacks combining 2022 and 2019. There were **17 mixed-year stacked rows** across the audited toggle views, counting repeated age/sex variants.

**Recommended correction:** select a common year for all components of each distribution, or explicitly show an incomplete distribution. Do not rescale incompatible observations to 100. Retain the legitimate per-country reference-year differences in ordinary rankings.

### 3. Invalid source percentages reach the finance chart unchanged

**Location:** `R/pages/chapterC.R:262`; general numeric handling in `R/sdmx.R:364` and `372`.

C3's Switzerland funding stack uses 2020 government funding of **275.968435%**, private funding of **31.747184%**, and international funding of 0%: **307.715619%** in total. The live OECD response returned these same observations, with `UNIT_MEASURE=PT_EXP`, `UNIT_MULT=0`, and normal-value flags. The filters and the chart's primary-through-post-secondary scope are correct; this is a source-data anomaly plus missing dashboard validation.

The same saved government series has other historical values above 100. Historical `gov_exp_share` rows also contain impossible percentages, although these are not the latest observations displayed by C1.

**Recommended correction:** reject or visibly flag impossible share observations and avoid presenting them as valid 100% stacks. Investigate with the data producer or use a separately verified reconstruction; do not invent a corrected Swiss percentage. Refreshing the snapshot alone will not fix the live-confirmed anomaly.

### 4. Published aggregate components cannot always be stacked as a 100% distribution

**Locations:** `R/pages/chapterB.R:319`; A1, D2 and funding stacks.

For bachelor's enrolment in 2023, both the saved and live institution responses contain:

| Aggregate | Public | Private | Sum |
|---|---:|---:|---:|
| OECD | 69.361547% | 36.352738% | 105.714286% |
| EU25 | 76.353352% | 27.813315% | 104.166667% |

The OECD stack also totals 105.7143% in the master's and doctoral views. D2's primary teacher-age OECD components total 97.2222%; A1 has smaller aggregate discrepancies. These are the supplied component values, not calculation errors introduced by the chart.

Different coverage or source inconsistencies may explain non-additivity; this audit does not establish the producer's cause. The [OECD reader's guide](https://www.oecd.org/en/publications/education-at-a-glance-2025_1c0d9c79-en/full-report/reader-s-guide_c747c85e.html) explains that aggregate coverage depends on the countries included in the comparison.

**Recommended correction:** validate additivity before stacking. Use separately labelled component comparisons or a verified common-coverage aggregate. Do not silently normalise published means and retain the label “OECD average”. Small residuals due to rounding or unclassified observations also need to be distinguished from major inconsistencies.

### 5. B4 promises a gender breakdown by field but queries totals across fields

**Locations:** `R/pages/chapterB.R:390`, `453`, `460`, `475`, and page subtitle.

The title says “Share of women among new tertiary entrants by field”. The `gender_share` flow has **only `EDUCATION_FIELD=_T`**. The chart actually compares tertiary levels for the selected country, or countries at bachelor's level. No field breakdown is fetched or plotted.

The UOE workbook's `Dataflows!F15:G15` describes the gender-share dataset accordingly.

**Recommended correction:** change the title/subtitle to gender shares **by level/by country**, matching the existing chart. A real field-specific gender breakdown would require a different validated query/calculation.

### 6. B5 outbound shares still use a denominator assembled from different years and incomplete totals

**Locations:** `R/pages/chapterB.R:39`, especially lines 54–67, and `ch_b5_dest`.

The earlier correction correctly multiplies each host's origin share by that host's mobile-student count and joins the two in the same year. However, it then chooses each host's latest year independently and sums those host counts into one denominator.

For Germany, the destination chart uses Austria 2023 but the Netherlands 2022. **38 of the 50 selected origin countries** produce destination charts spanning multiple years. These are not a distribution of one year's students abroad, even though individual tooltips retain the component years.

The count aggregation also accepts incomplete level coverage. For example, the Netherlands' 2022 doctoral count is explicitly `O` / “Missing value”; the code sums the other three levels and treats the result as a tertiary total. Its displayed German destination share is 18.5947%, but a fully comparable value was not established. Some other absent levels are flagged as included elsewhere, which must not be confused with genuinely missing data.

**Recommended correction:** establish a common reference year and comparable covered-host totals before normalising, including an explicit missing/included-level policy. Otherwise label this as an estimate based on heterogeneous years/coverage, not an exact outbound distribution.

### 7. Several education-level labels still describe a narrower category than the data

**Locations:** A1/A3 series labels; A3/A4/A6 attainment toggles; A6 pay-gap level labels.

`ISCED11A_3_4` means **upper secondary or post-secondary non-tertiary education**, but the UI repeatedly labels it just “Upper secondary”. This is directly confirmed by the LSO workbook's `CL_ATTAINMENT_LEV!A37:E37` and the catalog.

**Recommended correction:** use the complete category name, with a consistently explained abbreviation if needed. Do not blindly change A4's earnings-reference label: its unit really does specify an upper-secondary earnings baseline. The LSO workbook (`Dataflows!H27`) additionally identifies country-specific exceptions to that baseline, which warrant a note rather than changing every denominator to levels 3–4.

Other label corrections:

- **B2 subtitle** still describes how VET students are distributed across levels, although the main chart now correctly shows the vocational share *within* a level (`chapterB.R:242`). The repeater toggle labelled “Lower secondary” specifically selects general programmes (`ISCED11_24`).
- **B3 mean-age note** says “first-time new entrants at tertiary level”, but the query is `mean_age`, `MEASURE=NENT`, for the selected level, including doctoral entrants (`chapterB.R:285`, `340`). The UOE workbook's `Dataflows!F7:G7` describes new entrants, while `F28:G28` explicitly defines the distinct first-time-tertiary flow. Label this “new entrants to the selected level”.
- **D6 starting-age title** says starting age of compulsory education. `INT_AGE` means starting age of the **specified education level** (NESLI `CL_MEASURE!F16`). With lower secondary selected, Germany is 10 and France is 11; these are not the ages when compulsory schooling begins. Label the selected level explicitly (`chapterD.R:507`, `530`).
- **D6 geographical notes** promise national systems only, with a Belgian-community exception. All nine D6 views also include `UKB` and `UKM`. The three-letter-code filter does not exclude these UK subnational systems. Correct either the coverage note or the filter.

### 8. Country Profile and brief misdescribe comparison coverage and dates

**Location:** `R/pages/profile.R:108`, `128`, `149`, `187`, `322`, `412`.

The rank distribution uses all reporting countries accepted by `is_country()`, including partner countries. For tertiary attainment it contains **48 countries**. The brief nevertheless calls the resulting quartiles “OECD countries” and the report-card range the “OECD range”.

The profile calculates `year2` but never displays it on the comparison card. With Germany versus France, actual teacher salaries are dated 2024 and 2022 respectively, but only Germany's year appears. The same problem affects other indicators.

Sparklines position points by observation index rather than calendar year and stretch each country's series independently to the same width. For example, Germany's NEET sparkline covers 2016–2024 with no 2020 observation, while France's covers 2015–2024. Corresponding horizontal positions therefore do not represent corresponding years.

**Recommended correction:** describe the rank universe as “reporting countries”, or actually filter to OECD members. Display each country's reference year and align sparkline points on a shared calendar axis. Also identify profile teacher-relative-pay figures as statutory pay after 15 years, including in generated prose.

### 9. Local snapshot coverage omits a valid profile query

**Location:** `R/pages/profile.R:46`, `519`; snapshot manifest/build verification.

The current government-share profile query (`fund_source`, levels 1–8, source `S13`, start 2005) has no matching snapshot file. The live query succeeds and returns, for example, Germany **86.967684%** and France **82.632206%** in 2022.

In read-only mode, the profile's error-catching can turn this valid indicator into a missing result. The stored manifest/health count of 256 is therefore not sufficient evidence that the current page definitions are fully covered.

**Recommended correction:** rebuild the expected-query manifest from current page definitions and include all profile indicators, then fill the missing query. Compare expected query identities, not just entry counts. No application snapshot was refreshed in this audit.

## Additional interpretation and provenance issues

- A5 picks the latest year independently per field. Its field-attainment distribution for Luxembourg combines 2024 and 2021. Fourteen countries' unemployment-by-field comparisons also mix years; those rates are not additive, but the within-country year differences should be explicit. A5's earnings fallback reports “No earnings-by-field data for OECD” when France is selected (`chapterA.R:512`); no successful misattributed fallback was observed because the fallback currently has no values.
- D2's tertiary “teachers” category means academic staff; D3/D4 pay and D5 teaching-time definitions concern full-time staff. Finance's per-student amounts use **full-time-equivalent students**, and funding-source distributions are **after transfers**. The matrices identify these qualifications; adding them to panel notes would improve precision without changing values.
- B5's mobile-student concept includes homecoming nationals (`CL_MOBILITY!E16` in the UOE workbook); the profile already mentions this but the inbound panel does not. The origin panel explicitly removes homecoming nationals without renormalising, so its denominator remains the source's full mobile-student population.
- Source modals list only explicitly passed filters, omitting dimensions auto-pinned by the key builder. With an empty explicit filter list, “all available breakdowns included” is inaccurate (`R/ui_helpers.R:216`). Show the effective query dimensions and units, including automatic totals/defaults.
- The current profile GDP card links to C2 (early-childhood finance), although its primary-to-tertiary GDP query corresponds to C1.
- The local snapshot is not currently daily-fresh. This does not establish a deployment-worker problem; no deployed instance was inspected. About's unconditional freshness claim should reflect actual snapshot state.

## Earlier fixes verified

| Area | What is correct now | Remaining qualification |
|---|---|---|
| A2 / A6 NEET | Non-education and non-employment codes, ages and sex selections match the labels; unemployed and inactive components are distinct. | Clarify formal education/training in methodology if more detail is wanted. |
| A3 unemployment duration | Uses 12+ months and percentage of the unemployed subgroup, rather than the labour-force denominator. | Attainment category labels still need the level-4 qualification. |
| A4 earnings distribution | Combines the disjoint >150–200% and >200% median bands, only when their years match. | The zero-value exclusion is unnecessary; no displayed numerical mismatch was established from it. |
| A5 field comparisons | Explicit broad-field selection avoids mixing nested broad/narrow/STEM categories. | Field years and missing grouped fields limit comparability. |
| A6 migration | Native-born uses migration age `_Z`; foreign-born uses `_T`. Earnings units use the intended native-born/men denominators. | Country-specific earnings comparability notes still matter. |
| B2 VET | Vocational enrolment divided by parent-level enrolment in a common year; all nine level/sex views populated. School-only share is the complement of combined school/work-based VET. | Stale subtitle/repeater label; future impossible derived percentages need guards. |
| B3 entry | `first_time_tert` is correctly presented as the distribution of first-time tertiary entrants across entry levels, not an entry rate. Part-time and institution queries pin their intended dimensions. | Mean-age label and non-additive aggregate stacks. |
| B4 field distribution | Uses `grad_field` with `SEX=_T`, instead of averaging female and male distributions. All three measure selections resolve. | Gender chart title promises a different breakdown; omitted generic/unknown fields should be explained. |
| B5 destinations | Correct host-share-times-host-count direction; numerator/count join preserves the host year. | Cross-host denominator years and incomplete totals remain unresolved. |
| C1 expenditure derivations | Staff/current ratios and current/capital splits use compatible units and same-year components. The common million-dollar multiplier cancels in these ratios. | Source-range validation and available-year coverage remain relevant. |
| C2–C5 spending | Level, institutional coverage, source, PPP units and GDP-per-capita units are correctly selected. C3's broad funding level is now correctly stated in its panel title. | Funding distributions need the validation above; add FTE/after-transfer notes. |
| D1 | Class-size and student/teacher-ratio measures and levels are correctly selected. | No additional data/label mismatch found. |
| D3 / D4 | Teacher versus head, actual versus statutory, career stage, sex, age and salary/ratio units resolve correctly. Salary-trend saved base period is 2015 as labelled. Years-to-top uses `MEAN`, salary-range ratio uses `OBS`. | Add full-time/career-stage precision in relevant notes; this was not a complete live metadata refresh. |
| D5 hours | Teaching versus working hours, statutory versus actual, and annual versus total-level instruction time are correctly selected. | Subject exclusions are wrong. |

## Page coverage checklist

“No further mismatch found” means within this audit's saved-data and metadata coverage, not certification of every OECD observation.

| Page | Verdict / principal finding |
|---|---|
| Overview | Headline query/label mappings correct; add FTE/full-time precision. |
| Country Profile / brief | Rank-universe wording, comparison years, sparkline alignment, and missing funding snapshot query. |
| A1 | Mixed-year stacks; levels 3–4 labelled too narrowly; aggregate non-additivity. |
| A2 | No further mismatch found. |
| A3 | Correct rate/denominator selections; levels 3–4 labels too narrow. |
| A4 | Correct relative-earnings and income-band selections; attainment label/country baseline qualifications. |
| A5 | Correct broad-field filters; mixed field years and misleading missing-data fallback. |
| A6 | Correct migration and earnings selections; levels 3–4 labels too narrow. |
| B1 | Correct age/total-enrolment queries; “ages 3–5 (early childhood)” is an age description, not an early-childhood-only filter. |
| B2 | VET calculation fixed; stale subtitle and general-programme repeater label. |
| B3 | Correct first-entry distribution; mean-age label and aggregate institution stacks need correction. |
| B4 | Correct field distribution; gender chart is by level/country, not field. |
| B5 | Outbound denominator comparability unresolved; mobile/homecoming scope needs clarity. |
| C1 | Correct selected indicators/derivations; historical impossible source percentages need validation. |
| C2 | Correct spending labels; mixed-year funding stack. |
| C3 | Correct level labels; mixed-year funding stack and live-confirmed Swiss anomaly. |
| C4 | Correct level labels; mixed-year funding stack. |
| C5 | Correct spending/trend labels; mixed-year and non-additive funding stack. |
| D1 | No further mismatch found. |
| D2 | Correct workforce queries; aggregate age stack is not a 100% distribution. |
| D3 | Query mappings and saved index base correct; clarify full-time/career-stage scope. |
| D4 | Query mappings correct; clarify full-time scope. |
| D5 | Correct hours queries; compulsory flexible-subject categories wrongly excluded. |
| D6 | Starting age is for the selected level, not onset of compulsory schooling. |
| About | Effective-filter and actual-freshness claims need qualification. |

## Recommended implementation order

1. Correct D5's compulsory-subject exclusions and chart limit; correct the unambiguous B4, attainment, mean-age and starting-age labels.
2. Add common-year distribution selection, percentage range checks, and aggregate-additivity checks. Keep invalid/missing data visibly distinct from zeros.
3. Resolve B5's common-year and covered-level denominator before presenting destination shares as exact.
4. Correct profile rank/date/sparkline descriptions and align snapshot coverage with current queries.
5. Add semantic regression cases using Peru's attainment stack, Italy's flexible curriculum, the Swiss source anomaly, the OECD institution stack and the profile's differing comparison years.

Audit working evidence is retained locally under `.verify/semantic_audit/`: executed-query/view records, detailed country checks, workbook extracts and the three live CSV responses. These are diagnostic artifacts, not replacements for the application's data snapshot.
