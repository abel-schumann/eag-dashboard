# Requested changes

Implementation status reviewed on 5 September 2026. Checked items are implemented
in the primary Shiny edition, or were already fixed and have been checked against
the current code/catalog/snapshot. The JavaScript edition was unchanged and has since been removed from the working tree (see git history).
Items 27 and 43 remain open for the reasons recorded below.

**Runtime recheck, completed 6 September 2026:** R Shiny, Chromium and PDF validation now run successfully. The runtime review found and fixed encoding, chart-rendering, empty-chart and layout defects. The PDF download is verified (item 36). After the OECD rate limit recovered, snapshot expansion completed with `BUILD CLEAN`: 455 current responses, including all 200 B4 queries. Older cached data retain their original freshness date. See [the runtime review](shiny/docs/RUNTIME_REVIEW_2026-09-05.md) for evidence and two recorded OECD source anomalies. The original session notes below are retained as history.

- [x] 1	Multiple sites	Layout/Design/Navigation	Add a note that the dashboard presents a selection of data from EAG. More is available in EAG and on the data explorer
- [x] 2	Multiple sites	Layout/Design/Navigation	remove the numbering of the sites on the navigation pane as it does not correspond to the numbering in eag. E.g a1, a2, …
- [x] 3	A4	Language/Terminology/Wording	use the header 'how much more do tertiary educated workers earn' to be more precise
- [x] 4	Multiple sites	Layout/Design/Navigation	the chart type used for the theoretical starting age of compulsory education is not easy to read. Find a nicer chart
- [x] 5	Multiple sites	Data	Please order averages as all other countries, but keep them coloured differently from countries.
- [x] 6	Multiple sites	Data	update the data only weekly and change the text accordingly
- [x] 7	Overview	Layout/Design/Navigation	In the overview tab, replace one chart related to attainment with another chart
- [x] 8	Overview	Language/Terminology/Wording	Remove "all services" from the finance subtitle.
- [x] 9	Overview	Language/Terminology/Wording	In the left menu each word is capitalised. Change to sentence case.
- [x] 10	Overview	Other	The year is not displayed. It only appears when hovering over a country. It is wrong for the averages.
- [x] 11	Country Profile	Data	"Narrative:
	OECD averages quoted in these four bullet points do not match the OECD averages noted in the Headlines indicators. Not clear then what is correct and why there is a difference.
Suggestion: correct to ensure the consistency of values for averages across the headlines and the narrative part."
- [x] 12	Country Profile	Layout/Design/Navigation	remove the feature on the closest peers
- [x] 13	A1	Data	Peru is not adding up to 100%, why?
- [x] 14	A6	Language/Terminology/Wording	find a better term than migration gap. Do not use term triennial data.
- [x] 15	B1	Data	Enrolment rate by the age group 6-14 is missing
- [x] 16	B2	Data	Students in vocational programmes by education level - this was a wrong data flow.  Check if it has been fixed
- [x] 17	B2	Data	School-based vs combined school/work-based VET by country - We should create breakdowns by level of education
- [x] 18	B2	Data	Students in vocational programmes by education level and Share of grade repeaters by level of education don't seem fetching the data from a right source. Check if this has been fixed
- [x] 19	B2	Data	Share of grade repeaters by level of education doesn't fit well to this section focusing on Upper secondary education & VET. The scope of B1 can be extended and include this indicator.
- [x] 20	B3	Data	Mean age of new tertiary entrants by country - this dataset shows countries with data although they are missing in the original dataset in the data explorer. Check
- [x] 21	B4	Layout/Design/Navigation	How indicators are shown by default and the way of the breakdowns organized are different from the other chapters. This leads to confusion on the content of the data displayed and to less across country comparisons
- [x] 22	B4	Data	Share of women among new tertiary entrants by field doesn't show the data by field but by gender
- [x] 23	D3	Language/Terminology/Wording	"Wording of the chapter on teacher salaries is not consistent with the publication, for example:
• Actual teacher pay relative to tertiary-educated workers -> Teachers' actual salaries relative to workers' earnings
• Statutory salary by career stage -> Statutory salary by experience level
Suggestion: adjust the wording to EAG."
- [x] 24	D3	Data	"Teacher salary trend since 2000, Statutory teacher pay relative to tertiary-educated workers, How statutory salaries change over a teaching career: No data is displayed (whatever the country).
Suggestion: please check and correct."
- [x] 25	D5	Layout/Design/Navigation	"Instruction time by subject: not clear why data is displayed for primary level only. Only some of the subjects are displayed, and data are displayed for the highlight country only: it is not clear what is the total proportion of instruction time spent on these subjects
Suggestion:
•	add possibility to select the level of education.
• when showing time trends make sure axis starts at 0"
- [x] 26	D6	Language/Terminology/Wording	"Starting Age. Theoretical starting age of compulsory education: the title is confusing: it is not the starting age of compulsory education, but the theoretical starting age of different levels of education (within compulsory education).
Suggestion: adjust the title.
Number of grades in compulsory education: data or title is not correct.
Suggestion: make the necessary corrections.
Instruction days per year
Suggestion: clarify the level of education or include the possibility to select the level of education."
- [ ] 27	About & Methodology	Other	"“Each chart panel's Source button shows exactly which dataset and filter selections produced that chart, any quality flags the OECD attaches to the observations (breaks in series, estimates, provisional values), and links to the same dataset in the OECD Data Explorer”. This information is useful but the Source button provide incomplete information: the flags are not linked to countries, and when ""data are included in another category"" or when there is a ""time series break"" for certain countries, it is not possible to see from the dashboard which countries are concerned and how data are affected (for example when data include data from some other levels).
Suggestions: include in the Methodology section more specific references to sources where all the notes related to data can be found (Data Explorer, Education at a Glance 2026 and Education at a Glance 2026 Sources, Methodologies and Technical Notes)."
- [x] 28	Overview	Layout/Design/Navigation	For claude/codex: The figures get completely re-rendered when a country is chosen as comparison, but in reality, only a colour of the existing chart needs to change. A smoother transition is generally possible using a observer rather than a reactive. See the documentation of echarts4r looking for something related to caching
- [x] 29	Overview	Layout/Design/Navigation	For claude/codex: For subnational regions like the Flemish Community and the French Community, you should add the country name in parenthesis.
- [x] 30	Overview	Layout/Design/Navigation	There may be subnational regions missing or cases where the mapping of REF_AREA to name is not straightforward. For example: part A tends to use "Flemish region" whereas other parts of the publication use "Flemish community". Can we see this difference from the underlying data in the Data Explorer?
- [x] 31	Overview	Layout/Design/Navigation	Remove Russia from everywhere in the dashboard. Double check this and confirm.
- [x] 32	Overview	Layout/Design/Navigation	For claude/codex: The OECD, EU25 and G20 averages should keep their separate colouring but they should appear mixed in with the countries (i.e. the OECD average should be placed near the middle in a bar chart that is ordered in a descending manner)
- [x] 33	Overview	Layout/Design/Navigation	For claude/codex: The thousand's separator should be a space. This should be enforced everywhere (text, figures, tooltips)
- [x] 34	Overview	Layout/Design/Navigation	For claude/codex: The OECD, EU25 and G20 averages should keep their separate colouring but they should appear mixed in with the countries (i.e. the OECD average should be placed near the middle in a bar chart that is ordered in a descending manner)
- [x] 35	Overview	Layout/Design/Navigation	source under the figure should link to the corresponding data flow in the data explorer
- [x] 36	Country Profile	Layout/Design/Navigation	claude/codex: "Download country brief" button doesn't work. Fix
- [x] 37	Country Profile	Layout/Design/Navigation	claude/codex: The bubbles that say things like "12th highest out of 43" sometimes overflow the box. Prevent the overflow, or if difficult to do, truncate the output to end with ...
- [x] 38	Country Profile	Layout/Design/Navigation	claude/codex: Remove the box with "Add a second country with "Compare with"...". This adds noise and the average user doesn't actually need it
- [x] 39	Country Profile	Layout/Design/Navigation	claude/codex: Do not use the words "country note" anywhere in the website. That is a separate OECD output that we do not want to have confused with what is presented in this dashboard
- [x] 40	Multiple sites	Language/Terminology/Wording	claude/codex: The data is not, in fact, updated daily. Remove all mentions of this from the website
- [x] 41	B5	Language/Terminology/Wording	"include a methodology and notes section with links to eag and the 'sources, methodologies and technical notes'. On this page also include the following disclaimers verbatim ""This document, as well as any data and map included herein, are without prejudice to the status of or sovereignty over any territory, to the delimitation of international frontiers and boundaries and to the name of any territory, city or area.

The statistical data for Israel are supplied by and under the responsibility of the relevant Israeli authorities. The use of such data by the OECD is without prejudice to the status of the Golan Heights, East Jerusalem and Israeli settlements in the West Bank under the terms of international law.

Note by the Republic of Türkiye
The information in this document with reference to “Cyprus” relates to the southern part of the Island. There is no single authority representing both Turkish and Greek Cypriot people on the Island. Türkiye recognises the Turkish Republic of Northern Cyprus (TRNC). Until a lasting and equitable solution is found within the context of the United Nations, Türkiye shall preserve its position concerning the “Cyprus issue”.

Note by all the European Union Member States of the OECD and the European Union
The Republic of Cyprus is recognised by all members of the United Nations with the exception of Türkiye. The information in this document relates to the area under the effective control of the Government of the Republic of Cyprus.

Kosovo*: This designation is without prejudice to positions on status, and is in line with United Nations Security Council Resolution 1244/99 and the Advisory Opinion of the International Court of Justice on Kosovo’s declaration of independence."""
- [x] 42	B5	Language/Terminology/Wording	The figure title of "Where students from the highlight country study abroad" could very easily include the name of the actual country that was selected.
- [ ] 43	Multiple sites	Layout/Design/Navigation	claude/codex: Draw inspiration from the OECD Chart.Builder design system for figure colours, design elements, etc (https://www.figma.com/proto/hW14JOPbeBCOvvOD1zQEUz/OECD-chart-design-system)

### Review round of 26 November 2026

All pages
- [x] OECD logo in the header (official file from the OECD Data Explorer); "unofficial companion" wording removed.
- [x] Page introductions and chart subtitles rewritten in Education at a Glance terminology, after the figure changes below.
- [x] Long rankings repeat their value axis along the top of the chart.
- [x] Notes such as "Complete same-year distributions only…", "(a country's levels sum to 100)", "Each country shows its latest reported observation…" and "Missing subjects are not zero" removed.
- [x] Data Explorer links fixed: they now use the public data space `dsDisseminateFinalDMZ` (the old links failed with "The space dsDisseminate is invalid") and open on the chart's own selection.
- [x] Text names the selected country instead of "the highlight country".
- [x] Charts showing one country also show the OECD average (fields of study, subjects, teaching time by level, enrolment by age).

Pages
- [x] Overview: "Do tertiary graduates earn more?", school-year question replaced, "How much do countries invest per student?", links to EAG and the Data Explorer, NEET trend replaced by international students.
- [x] Country profile: clearer headings for relative earnings and work-based VET; narrative removed (page and PDF).
- [x] A1: completeness sentence removed; tertiary attainment by country of birth and fields of study added.
- [x] A3: separate gender buttons per chart; new title for the unemployment/participation/inactivity chart; unemployment by field of study added.
- [x] A4: earnings by field of study and women's earnings as a share of men's added.
- [x] A5 and A6 deleted (old links open A3 and A1); the employment-by-field and foreign-born earnings charts were dropped. Field data are shown as dots comparing the country with the OECD average.
- [x] B1: time trend replaced by enrolment rates by single year of age; repeaters fixed. The former flow was the gender split of repeaters (girls + boys = 100), not a repetition rate. It is now taken from "Repetition rate by level of education".
- [x] B2: VET distribution across levels replaced by enrolment of 15-19 year-olds in general and vocational upper secondary programmes. A published share of VET students within each level does not exist in the OECD data, and deriving it from counts is not allowed by the data policy.
- [x] B4: first chart now shows the distribution across all fields; the field buttons drive only the share-of-women chart.
- [x] C1: all/public sources toggle on expenditure per student. The %-of-GDP charts and trends (C1, C5) now use the finance full dataset (data to 2023), because the former %-of-GDP dataflow stopped at 2020/21.
- [x] D3: salary trend and statutory-salaries-vs-workers charts removed; career-progression chart reworded; school heads' charts added (D4 School heads deleted).
- [x] D4 Teaching time and D5 Instruction time split from the former D5, with teaching vs working time, teaching time by level, and total compulsory instruction time added; Canadian, Spanish and US regions removed (Belgian communities and UK nations kept).
- [x] D6: renamed "Organisation of compulsory education"; starting ages of all three levels shown together as dots; separate buttons per chart; reporting-area toggle removed.

### Follow-up from the review of the same version (26 November 2026)

- [x] Mobility page keeps only the territorial notices (methodology stays on About); the Türkiye and EU notes show their heading on its own line.
- [x] Menu search covers chart titles, notes, buttons and synonyms ("salary", "NEET", "expenditure"), with a "no results" message.
- [x] Every page change starts at the top; menu, card and footer links are real `?page=…&country=…` links that work in a new tab.
- [x] Selecting the United Kingdom or Belgium highlights England/Scotland and the Flemish/French Communities.
- [x] Key finance indicators: absolute amounts replaced by staff compensation as % of current expenditure and capital as % of total expenditure; "Who pays for education?" funding chart (primary to tertiary) added and linked from the overview.
- [x] Trend charts use a true year axis with straight lines; event labels no longer clip.
- [x] Dense three-series charts are full width (labour market, statutory salaries, working time), so legends are no longer cut off.
- [x] Subtitles name the comparison country too ("Germany, Austria and the OECD average").
- [x] Overview: questions corrected, international students default to bachelor's (as elsewhere), three-chart row without a gap, small grey reference years, OECD averages when no country is selected.
- [x] Charts note when an OECD/EU average is not shown (different reference year) or not available; field charts use each area's most complete year and note fields without an OECD value.
- [x] Earnings page titled "Earnings advantages", with the question in the introduction.
- [x] Field and subject dots sorted by the selected country and offset so overlapping values stay visible; in grouped and stacked bars the selected country's bars are drawn in orange shades and the comparison country's in teal shades (matching each series' lightness).
- [x] Reference lines at 100 (relative earnings, women's earnings), 1.0 (teachers' relative salaries) and 50 % (share of women).
- [x] Source dialog trimmed to the dataset, filters, years, flags and downloads; no space before punctuation after links.


## Item-by-item diff review

| Item | Implementation and evidence |
| --- | --- |
| 1 | Selection-of-EAG-data notice added to the overview, shared footer and methodology, with links to the publication and Data Explorer. |
| 2 | Removed chapter/page code badges from navigation and visible page/previous-next headings; route IDs remain stable. |
| 3 | A4 page header now asks “How much more do tertiary-educated workers earn?”. |
| 4 | D6 starting ages now use labelled dots on a numeric age axis; reporting-area views resize to fit rows. |
| 5 | Shared descending sorting interleaves averages and countries. Aggregate bars retain their separate colour; aggregate axis labels are also distinct. |
| 6 | Worker defaults to 604 800 seconds, prevents premature refresh after restart, preserves the next due date, and uses an eight-day freshness threshold. Copy and deployment guidance describe weekly scheduling. |
| 7 | Replaced the overview attainment trend with the NEET trend for ages 18–24. |
| 8 | Removed “all services” from the overview finance subtitle. |
| 9 | Sidebar chapter and page names use sentence case; NEET and VET remain uppercase. |
| 10 | Overview cards display their observation year. Country bar axes display each row’s own year, including independently dated aggregates; sorting preserves years. |
| 11 | Verified the narrative already uses the same fetched OECD value as headline cards, not the calculated cross-country mean. Added the OECD reference year to the narrative. |
| 12 | Removed closest-system UI, calculations, narrative and PDF sections. |
| 13 | Verified the existing common-year fix against the real snapshot: Peru’s default attainment components now use 2023 and sum to 100 within the stated tolerance. The previous independent latest components mixed 2024 and 2023 and summed to 131.3167%. |
| 14 | Changed “Migration gap” to “Differences by country of birth”; removed “triennial data” from visible notes. |
| 15 | Added ages 6–14 to both the B1 country comparison and trend. Catalog confirms Y6T14 exists; snapshot top-up is pending. |
| 16 | Verified B2 uses enrolment counts and same-year vocational/parent-level division rather than the across-level vet_dist distribution. |
| 17 | Added upper secondary, post-secondary non-tertiary and short-cycle tertiary controls to the school/work-based split; all codes exist in vet_share. Snapshot top-up is pending. |
| 18 | Verified the VET calculation and repeater query against the catalog. Repeaters uses DF_UOE_NF_SHARE_RPTR, the selected education level and separately pinned female/male observations. |
| 19 | Moved grade repetition, its controls and server output from B2 to B1; updated the page descriptions. |
| 20 | Verified mean_age pins NENT, mobility total and sex total, and only returns actual numeric observations. Snapshot Germany observations include 2021; a latest-year Data Explorer view can omit older reporters. Chart notes now disclose latest reported observations since 2015 and visible years. |
| 21 | B4 defaults to comparisons across all reporting countries. Shared field and level controls apply to both charts, with a measure control on the distribution chart. Snapshot top-up is pending. |
| 22 | Replaced the gender-total query with field_share, selecting female new entrants, the actual education field, level and total mobility. The catalog/workbook describes shares within each field by gender. Snapshot top-up and live numeric verification are pending. |
| 23 | Updated D3 actual/statutory salary comparison wording and “experience level”. |
| 24 | The reported missing-series filters were already corrected. Rechecked real snapshot responses for statutory/actual trends, relative statutory salaries and salary progression: each stored query has numeric observations. |
| 25 | Added primary/lower-secondary subject controls, a visible reported-subject total and reference year, and an explicit missing-subject note. Retained all available compulsory subjects including flexible/choice categories. The teaching-hours trend starts at zero. New level snapshot top-up is pending. |
| 26 | D6 headings specify the selected level for starting age, compulsory grades and instruction days. Moved shared level/area controls above all three charts. |
| 27 | PARTIAL: expanded methodology references and explained the limitations of flag summaries. Linked the verified EAG publication index, Data Explorer and 2025 technical notes. Direct 2026 publication/technical-note links could not be verified; the OECD index currently lists 2025 as its latest edition. Do not invent 2026 URLs. |
| 28 | Overview country bars isolate selection dependencies and use an observer/message handler to update the existing ECharts instance with a colour transition. Values/order/years remain intact; added passing handler checks and a browser regression assertion (browser execution blocked). The trend still updates its selected-country data. |
| 29 | Flow labels preserve Belgian/UK reporting systems and add parent countries in parentheses; Canadian, Spanish and US regional codes are also labelled with their country. |
| 30 | Checked underlying snapshot labels: BEFL/BFL currently both say Flemish Community, and BEFR/BFR French Community; this snapshot does not establish a Flemish Region/Community distinction. Added flow-specific label preservation so distinct future labels are not overwritten, plus an all-reporting-areas D6 view for previously omitted provinces/regions. |
| 31 | Russia is excluded before data shaping in REF_AREA, ORIGIN and DESTINATION, from country selection/ranks, and from the underlying CSV download. Shared sorting also excludes it. Passing regressions confirm all geographic roles. Source snapshots/catalog remain intact as stored OECD inputs. |
| 32 | Same shared ordering/colour implementation as item 5; aggregates are no longer pinned. |
| 33 | Space thousands separators in R text/briefs, chart tooltips and numeric axes. Calendar-year axes remain ungrouped; numeric CSV values remain machine-readable. |
| 34 | Duplicate of items 5/32; covered by the same shared sorting and regression checks. |
| 35 | Every chart footer links to the actual queried flow(s) and version in Data Explorer. Cached link metadata is reapplied after page reinsertion; overview queries now record their own provenance reliably. |
| 36 | VERIFIED in the subsequent R Shiny runtime review: browser PDF download passed, and all four pages were rendered and visually checked. Original session evidence: set an explicit PDF MIME type, keep the download output active, and URL-encode the Chromium file URL. End-to-end download/PDF rendering remains unverified because Shiny/chromote and a browser cannot run in this session. Keep this item open until the real PDF download and rendered pages pass. |
| 37 | Rank chips have constrained width, shrink correctly and use ellipsis overflow on screen and in brief CSS. |
| 38 | Removed the idle compare invitation; the active comparison status/clear control is retained. |
| 39 | Removed the prohibited two-word output name from the live Shiny interface and brief generator. |
| 40 | Removed daily refresh claims from the live interface; copy describes a weekly schedule rather than guaranteeing a fresh observation. |
| 41 | Added the shared methodology/notes section to B5 and About, including publication/Data Explorer/technical-note links and all five supplied territorial notices verbatim. The exact-text regression passes. |
| 42 | B5 destination chart heading now names the selected country through a reactive title. |
| 43 | BLOCKED: the supplied Figma prototype failed to load through web access, and browser discovery returned no available browser. No claim of matching the OECD Chart.Builder system is made; this design-reference review remains outstanding. |

## Checks

Passed:

- Base-R parsing of every Shiny R file.
- `Rscript --vanilla tools/test_requested_changes.R` (core behaviours, exact notices and real local snapshot checks).
- `Rscript --vanilla tools/test_accessibility.R`.
- `node --check www/app.js` and `node tools/test_chart_updates.js`.
- `python tools/audit_r_pages.py`: 95 query calls checked against the catalog; no unknown literal flow/dimension/code.
- `git diff --check` after correcting whitespace found during review.

Attempted but blocked by unavailable/inaccessible packages: `test_boot.R`,
`test_charts.R`, `test_improvements.R`, `test_data_contracts.R`,
`test_tooltip_years.R`, `test_value.R`, `click_test.R` and `build_snapshot.R`.
The existing user library returned Access denied; installation into a workspace-local
library also failed because outbound sockets are denied. Browser discovery returned
“No browser is available”. No successful PDF or visual-layout validation is claimed.

Verified publication references: [EAG editions](https://www.oecd.org/en/publications/education-at-a-glance_19991487.html),
[2025 technical notes](https://www.oecd.org/en/publications/education-at-a-glance-2025-sources-methodologies-and-technical-notes_fcfaf2d1-en.html).
The [echarts4r proxy documentation](https://echarts4r.john-coene.com/articles/proxies)
was reviewed for item 28; the implementation uses a Shiny observer and an ECharts
option update because only existing point styles change.
