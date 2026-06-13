# EAG Dashboard — Architecture & Page Plan

Static, zero-build web app (ES modules, served over HTTP). Live data from the OECD SDMX API
(`https://sdmx.oecd.org/public/rest`), agency `OECD.EDU.IMEP`. Charts via Chart.js 4 (CDN).

## Files

```
index.html          shell: header, sidebar nav, controls bar, page containers
css/style.css       OECD design system
js/catalog.js       AUTO-GENERATED dataflow catalogue (FLOWS, AREA_NAMES) — do not edit
js/sdmx.js          pipeline: key builder, fetch+parse+cache, shaping helpers
js/charts.js        Chart.js factories (bar/grouped/stacked/line) with OECD styling
js/ui.js            state, router (hash-based), nav rendering, loading/error helpers
js/app.js           entry point; imports pages, registers PAGES, boots router
js/pages/*.js       one module per chapter: overview.js, chapterA.js ... chapterD.js
```

## Module contracts

### js/sdmx.js
- `fetchData(flowKey, filters, {start, end})` → `Promise<rows>`; `filters` maps DIM id →
  code string or array (joined with `+`). Unspecified dims are wildcards, except dims with
  exactly one allowed code (auto-pinned) and `STATISTICAL_OPERATION` (defaults to `OBS`).
  Rows are objects keyed by CSV header (`REF_AREA`, `TIME_PERIOD`, `OBS_VALUE`, plus a
  `<DIM>_LABEL` entry for each labelled column).
- `val(row)` → number|null; `latestByArea(rows)` → Map area→row (most recent year);
  `byYear(rows, area)` → `{years, values}`; `uniq(rows, col)`.

### js/charts.js
- `barH(canvasId, items, opts)` — items `[{code,label,value}]`; sorts desc, pins OECD/EU/G20
  averages on top in accent color, highlights `state.country`.
- `groupedH(canvasId, labels, series, opts)`, `stackedH(canvasId, labels, series, opts)`,
  `line(canvasId, labels, series, opts)`. All destroy any previous chart on the canvas and
  size the canvas by row count. `opts`: `{unit, barH, max, legend}`.

### js/ui.js
- `state = {page, country, params}` — `country` is the highlight country (default `DEU`).
- `registerPages(map)`, `goPage(id)` (hash router `#/A1`), `pbtn` toggle-button helper that
  stores into `state.params` and reloads the current page.
- `loader(id, on)`, `error(id, msg)`, `statCard(id, value, suffix)`.

### Page modules
Each exports `pages = { A1: {title, subtitle, render(el), load()} ... }`. `render` returns
the page's inner HTML (chart panels with `<canvas>`), `load` fetches and draws. Pages must
catch errors per panel and show `error(...)`, never blank.

## Navigation map (EAG-inspired)

**Overview** — hero stats (tertiary attainment, expenditure/student, NEET rate, teacher
salary) + 2 featured charts.

**A — Education Outcomes & Earnings**
- A1 Educational attainment (`attainment`): stacked distribution by country; tertiary by
  age group 25-34 vs 55-64; trend line for highlight country.
- A2 Transition to work — NEET (`neet`): NEET rates 18-24 by country; by gender.
- A3 Employment by attainment (`emp_rate`, `unemp_rate`): rates by attainment level;
  unemployment comparison.
- A4 Earnings (`earn_rel`, `earn_distr`): relative earnings by attainment; earners below
  median by attainment.
- A5 Field of study (`attainment_field`, `emp_rate_field`, `earn_field`): distribution and
  outcomes by field.
- A6 Equity (`attainment_migr`, `earn_gender`): attainment by birthplace; gender earnings gap.

**B — Access, Participation & Progression**
- B1 Enrolment by age (`enrol_rate`): rates at key ages; early childhood (ISCED 0) focus.
- B2 Upper secondary & VET (`vet_dist`, `vet_share`): VET share of upper secondary;
  school- vs work-based.
- B3 Tertiary entry & profile (`first_time_tert`, `ptft_share`, `inst_share`): first-time
  entry; part-time share; public/private institutions.
- B4 Fields of study (`field_share`, `gender_share`): new entrants by field; gender balance.
- B5 International mobility (`mobile_share`, `students_abroad`, `mobile_origin`): inbound
  share; outbound nationals; origin mix.

**C — Financial Resources**
- C1 Spending per student (`exp_per_student`): USD PPP by level.
- C2 Share of GDP (`exp_gdp`): % of GDP by level.
- C3 Public & private funding (`fund_source`): government/private/international split.
- C4 Government budgets (`gov_exp_share`): education share of total government expenditure.
- C5 What money buys (`exp_staff`, `exp_cur_cap`): staff compensation; current vs capital.

**D — Teachers & the Learning Environment**
- D1 Class size & ratios (`class_size`, `stu_teacher_ratio`).
- D2 Teacher workforce (`teacher_gender`, `teacher_age`): feminisation; ageing.
- D3 Teachers' salaries (`sal_statutory`, `sal_actual`, `sal_sta_rel`, `sal_sta_change`,
  `sal_trend_sta`): statutory scales by experience; actual vs tertiary-educated workers;
  trends.
- D4 School heads (`sal_head_sta`, `sal_head_act`).
- D5 Time (`teach_time_sta`, `teach_time_act`, `instr_time`, `instr_time_subj`,
  `school_org`): teaching hours; instruction time by level/subject.

## Design system (OECD look)

- Font: "Source Sans 3" (Google Fonts), fallback system sans.
- Colors: OECD blue `#003865` (primary, header), bright blue `#0070CC` (interactive),
  teal `#00877A`, orange `#E87722`, red `#C6002B`, light blue `#9DC3E6`, grey `#6D6E71`.
  Page background `#F4F6F8`, panels white, 1px borders `#E1E5EA`.
- Header: dark blue band, "OECD" wordmark, publication title, edition badge.
- Sidebar: white, collapsible chapter groups with colored letter badges (A blue, B teal,
  C orange, D red), active indicator left border.
- Chart panels: white cards, small uppercase grey kicker, bold title, source line
  ("Source: OECD Education at a Glance / OECD Data Explorer, <flow name>").
- Controls bar under header: highlight-country select; per-page toggle buttons (pbtn).

## SDMX gotchas (learned, verified)

- Data URL: `{base}/data/OECD.EDU.IMEP,{flowId},{version}/{key}?format=csvfilewithlabels&startPeriod=&endPeriod=`
  where key = codes joined by `.` in `FLOWS[k].dims` order; empty = wildcard; `+` = OR.
- Always pin `STATISTICAL_OPERATION: 'OBS'` where present (else duplicate SE rows).
- csvfilewithlabels pairs each code column with a label column; OBS_VALUE may be empty.
- 404 = no data for that key combination (treat as empty, not fatal).
- Codes vary per dataflow — always look them up in `FLOWS[key].codes` from catalog.js,
  never assume.
