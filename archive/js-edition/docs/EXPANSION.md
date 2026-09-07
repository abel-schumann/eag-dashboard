# Dashboard expansion plan (task 2) — more indicators & subgroup selectors

Spec for per-chapter implementation agents. Read `docs/PAGE_GUIDE.md` first — all its
correctness rules apply. Codes below were verified against `js/catalog.js`; still re-check
with `python tools/digest.py <flow>` before use. After editing a chapter, run
`python tools/audit_pages.py js/pages/chapter<X>.js` — it must report no NEW issues
(grouped-by wildcard dims and `verify manually` notes for values you resolved are OK).

## Chapter A (chapterA.js)

1. **A1 attainment stack** — add a SEX toggle (`_T`/`F`/`M`, labels Total/Women/Men)
   next to the existing age toggle (`pbtnGroup('a1-sex', …)`).
2. **A2 NEET rate panel** — add AGE toggle: `Y18T24` (default), `Y15T19`, `Y20T24`,
   `Y15T29`. Same flow `neet`, AGE codes verified.
3. **A3** — extend the second panel into a measure switcher: toggle
   Unemployment (`unemp_rate`) / Labour-force participation (`lf_rate`) /
   Inactivity (`inactivity`). All three flows share the same dim layout
   (SEX, AGE `Y25T64`, ATTAINMENT_LEV 3 bands, rest auto-pinned). Keep the
   existing sex toggle wired to both panels.
4. **A5** — new panel using `attainment_field`: "What tertiary-educated adults studied" —
   distribution across broad fields (F01…F10) for highlight country vs OECD
   (`SEX:_T, AGE:Y25T64, ATTAINMENT_LEV:ISCED11A_5T8`, unit % of population subgroup).
   Note FREQ is triennial; use `{start:'2010'}`.
5. **A6 migration panel** — add AGE toggle `Y25T64` (default) / `Y25T34`.

## Chapter B (chapterB.js)

1. **B2 VET distribution** — add SEX toggle (`_T`/`F`/`M`).
2. **B3** — new panel from `mean_age`: "How old are new entrants?" — mean age of
   first-time tertiary entrants (`MEASURE:NENT, SEX:_T, MOBILITY:_T`), EDUCATION_LEV
   toggle `ISCED11_6` (default) / `ISCED11_5` / `ISCED11_7` / `ISCED11_8`. Unit: years.
3. **B2 or B3** — new panel from `repeaters`: share of repeaters, EDUCATION_LEV toggle
   (`ISCED11_1`/`ISCED11_24`/`ISCED11_34`). NOTE: SEX has only F and M (no total) —
   show grouped bars Women vs Men.
4. **B5 inbound mobility** — add EDUCATION_LEV toggle: `ISCED11_5T7` (default, "All
   tertiary"), `ISCED11_6` Bachelor's, `ISCED11_7` Master's, `ISCED11_8` Doctoral.

## Chapter C (chapterC.js)

1. **C1 spending per student** — extend level toggles with `ISCED11_0` (early childhood)
   and `ISCED11_2` / `ISCED11_3` split if data present (verify live first).
2. **C2** — add a country-trend comparison panel is already there; instead add
   EXP_SOURCE toggle on the bar panel: `_T` (default) vs `S13` (public only) — check
   codes in `exp_gdp` first.
3. (More C additions may come from new dataflows — TBD after full dataflow scan.)

## Chapter D (chapterD.js)

1. **D3** — new panel from `sal_sta_rel`: statutory salaries relative to
   tertiary-educated workers (`MEASURE:SAL_STA_REL_TER, UNIT_MEASURE:FCTR_EARN_FT_TER,
   PERS_QUAL_LEV:TYP_EXP?` — check codes; PERS_EXP_LEV toggle EXP15 default) with
   EDUCATION_LEV toggle (`ISCED11_1`/`ISCED11_24`/`ISCED11_34`).
2. **D3** — new panel from `sal_sta_change`: two views (pbtn toggle):
   "Top-of-scale vs starting salary ratio" (`MEASURE:SAL_STA_COM_RANGE,
   UNIT_MEASURE:FCTR_SAL_EXP0`) and "Years to reach the top"
   (`MEASURE:SAL_STA_COM_YRTOP, UNIT_MEASURE:Y`). Pin `PERS_QUAL_LEV:TYP`,
   `STATISTICAL_OPERATION:OBS`.
3. **D3 trend panel** — add toggle Statutory (`sal_trend_sta`, current behaviour) vs
   Actual (`sal_trend_act`: `UNIT_MEASURE:IX, PRICE_BASE:_Z`, EDUCATION_LEV ISCED11_24).
4. **D3 actual salaries** — add SEX toggle (`_T`/`F`/`M`) — gender pay gap in teaching.
5. **New page D6 "The School Year"** from `school_org` (3 panels):
   - Starting age of compulsory education (`MEASURE:INT_AGE, UNIT_MEASURE:Y`)
   - Number of grades (`MEASURE:INT_GRA, UNIT_MEASURE:GRDS`)
   - Instruction days per year (`MEASURE:INT_TIME, UNIT_MEASURE:D_Y`)
   EDUCATION_LEV toggle (`ISCED11_1`/`ISCED11_24`/`ISCED11_34`) shared or per panel.
   ⚠ school_org areas include ~90 subnational regions (CA10…, ES11…, GB-ENG…): filter
   items to codes matching `/^[A-Z]{3}$/` plus averages (keeps BFL/BFR communities —
   consistent with EAG practice).
   Register D6 in `js/app.js` NAV (title: "The School Year").

## New dataflows (added to catalog 2026-07-03 — digests in docs/digest_new.txt)

7 new flows now in `js/catalog.js`. Page assignments:

- **A3** — `unemp_duration`: long-term unemployment (12+ months, `DURATION_UNEMP:M_GE12`)
  as % of unemployed (`UNIT_MEASURE:PT_UNEMPT_SUB`) by attainment band (`_T`,
  `ISCED11A_0T2`, `ISCED11A_3_4`, `ISCED11A_5T8` toggle). MEASURE has 2 codes (POP /
  UNEMPLOYMENT) — verify live which pairs with PT_UNEMPT_SUB. Triennial → `{start:'2010'}`.
- **A5** — `unemp_field`: unemployment rate of tertiary adults by broad field (F01…F10),
  `ATTAINMENT_LEV:ISCED11A_5T8, AGE:Y25T64, SEX:_T`. Triennial → `{start:'2010'}`.
- **A6** — `neet_migr`: NEET rates native- vs foreign-born (`BIRTH_PLACE:NB/FB`,
  `AGE:Y18T24`, `SEX:_T`, `EDU_STATUS:NED`, `LABOUR_FORCE_STATUS:NE`,
  `MIGRATION_AGE`: `_Z` for NB, `_T` for FB — same pattern as attainment_migr).
  Triennial → `{start:'2010'}`.
- **A6** — `earn_native`: earnings of foreign-born relative to native-born workers
  (`BIRTH_PLACE:FB, MIGRATION_AGE:_T, ATTAINMENT_LEV:_T, AGE:Y25T64, SEX:_T,
  WORK_TIME_ARNGMNT:_T`, unit = % of native-born earnings). Triennial → `{start:'2010'}`.
- **B4** — `grad_field`: distribution of GRADUATES by broad field (13 field codes incl.
  F05T07 STEM aggregate; `MEASURE:GRAD, EDUCATION_LEV:ISCED11_5T8, MOBILITY:_T, SEX:_T`) —
  complements the new-entrants view; consider a NENT/GRAD toggle on the B4 field panel.
- **B5** — `mobile_dest`: where students from the highlight country study abroad
  (`REF_AREA:state.country`, DESTINATION grouped-by wildcard — 225 codes with aggregates:
  filter to `/^[A-Z]{3}$/` like the mobile_origin fix, top 10, exclude null/0).
- **D5** — `teach_time_trend`: line since 2000, highlight country vs OECD if present in
  areas (check `flowMeta('teach_time_trend').areas` — includes OECD? verify; else omit),
  EDUCATION_LEV toggle (`ISCED11_1` default / `ISCED11_24` / `ISCED11_34`).
