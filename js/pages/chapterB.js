// Chapter B — Students and the Learning Environment
import { fetchData, val, latestByArea, byYear } from '../sdmx.js';
import { barH, groupedH, stackedH, line, areaLabel, sortItems, PALETTE } from '../charts.js';
import { state, panel, loader, error, pbtnGroup, param } from '../ui.js';

const SRC = 'OECD Education at a Glance, OECD Data Explorer (live SDMX query)';

export const pages = {

  // ── B1: Enrolment Across the Life Course ──────────────────────────────────

  B1: {
    title: 'Enrolment Across the Life Course',
    subtitle: 'Who is in education, and at what age? ' +
      'Compare enrolment rates from early childhood through adulthood across OECD countries, ' +
      'and track how participation has changed over time for the highlight country.',
    render() {
      return `
      ${panel({
        id: 'b1-rate', kicker: 'Enrolment Rate',
        title: 'Enrolment rate by country and age group',
        note: 'Percentage of population in the same age group enrolled in formal education',
        source: SRC + ' — enrol_rate',
        controls: pbtnGroup('b1-age',
          [
            ['Y3T5',   'Ages 3–5 (early childhood)'],
            ['Y15T19', 'Ages 15–19'],
            ['Y20T24', 'Ages 20–24'],
            ['Y25T29', 'Ages 25–29'],
          ],
          'Y15T19'),
      })}
      ${panel({
        id: 'b1-trend', kicker: 'Trend',
        title: 'Enrolment rate over time — highlight country vs OECD',
        note: 'Percentage of population in the same age group enrolled in formal education',
        source: SRC + ' — enrol_rate',
        controls: pbtnGroup('b1-trend-age',
          [
            ['Y3T5',   'Ages 3–5'],
            ['Y15T19', 'Ages 15–19'],
            ['Y20T24', 'Ages 20–24'],
            ['Y25T29', 'Ages 25–29'],
          ],
          'Y15T19'),
      })}`;
    },
    async load() {
      await Promise.allSettled([this._rate(), this._trend()]);
    },
    async _rate() {
      const id = 'b1-rate';
      loader(id, true);
      try {
        // enrol_rate: SEX (3 codes) — pin _T; EDUCATION_LEV (21 codes) — pin _T (total)
        // AGE (63 codes) — toggled via param; all other dims pinned in digest
        const age = param('b1-age', 'Y15T19');
        const rows = await fetchData('enrol_rate', {
          EDUCATION_LEV: '_T',
          SEX: '_T',
          AGE: age,
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r) }));
        barH('ch-' + id, items, { unit: '%', max: 100, decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _trend() {
      const id = 'b1-trend';
      loader(id, true);
      try {
        // Trend for highlight country vs OECD — check OECD aggregate exists in enrol_rate areas
        const age = param('b1-trend-age', 'Y15T19');
        const rows = await fetchData('enrol_rate', {
          REF_AREA: [state.country, 'OECD'],
          EDUCATION_LEV: '_T',
          SEX: '_T',
          AGE: age,
        }, { start: '2000' });
        const mine = byYear(rows, state.country);
        const oecd = byYear(rows, 'OECD');
        const years = [...new Set([...mine.years, ...oecd.years])].sort();
        const pick = s => years.map(y => {
          const i = s.years.indexOf(y);
          return i < 0 ? null : s.values[i];
        });
        line('ch-' + id, years, [
          { label: areaLabel(state.country), data: pick(mine), color: '#E87722' },
          { label: 'OECD average',           data: pick(oecd), color: '#003865' },
        ], { unit: '%' });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── B2: Upper Secondary & VET ─────────────────────────────────────────────

  B2: {
    title: 'Upper Secondary & VET',
    subtitle: 'How many students take a vocational path at upper secondary level? ' +
      'See the share in vocational programmes by country, and how VET is split ' +
      'between school-based and combined school-and-work-based programmes.',
    render() {
      return `
      ${panel({
        id: 'b2-dist', kicker: 'VET Distribution',
        title: 'Students in vocational programmes by education level',
        note: 'Share of students in vocational programmes within each level (%)',
        source: SRC + ' — vet_dist',
        controls: pbtnGroup('b2-dist-lev',
          [
            ['ISCED11_35', 'Upper secondary'],
            ['ISCED11_45', 'Post-secondary non-tertiary'],
            ['ISCED11_55', 'Short-cycle tertiary'],
          ],
          'ISCED11_35'),
      })}
      ${panel({
        id: 'b2-share', kicker: 'VET Programme Type',
        title: 'School-based vs combined school/work-based VET by country',
        note: 'Share of upper secondary VET students in school-based and work-combined programmes (%)',
        source: SRC + ' — vet_share',
      })}`;
    },
    async load() {
      await Promise.allSettled([this._dist(), this._share()]);
    },
    async _dist() {
      const id = 'b2-dist';
      loader(id, true);
      try {
        // vet_dist: EDUCATION_LEV (4 codes) — toggled; SEX (3 codes) — pin _T; AGE pinned _T
        const lev = param('b2-dist-lev', 'ISCED11_35');
        const rows = await fetchData('vet_dist', {
          EDUCATION_LEV: lev,
          SEX: '_T',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r) }));
        barH('ch-' + id, items, { unit: '%', max: 100, decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _share() {
      const id = 'b2-share';
      loader(id, true);
      try {
        // vet_share: EDUCATION_LEV has 3 codes: ISCED11_35SW, ISCED11_45SW, ISCED11_55SW
        // Use ISCED11_35SW (upper secondary school+work-based) — this represents the combined share
        // SEX (3 codes) — pin _T; AGE pinned _T
        // Fetch upper-secondary VET (ISCED11_35) from vet_dist for school-based context,
        // and ISCED11_35SW from vet_share for the combined school/work share.
        // vet_share unit is PT_ST_SUB = % within sub-group, so values are the share that is school+work-based.
        // Present as: school-only = 100 - share_sw; school+work = share_sw — stacked across countries.
        const [rSw] = await Promise.all([
          fetchData('vet_share', {
            EDUCATION_LEV: 'ISCED11_35SW',
            SEX: '_T',
          }, { start: '2015' }),
        ]);
        const mSw = latestByArea(rSw);

        const allCodes = [...mSw.keys()];
        const sorted = sortItems(allCodes.map(code => ({ code, value: val(mSw.get(code)) })));
        const labels = sorted.map(i => areaLabel(i.code));
        const codes  = sorted.map(i => i.code);

        stackedH('ch-' + id, labels, [
          { label: 'School+work-based VET', data: codes.map(c => val(mSw.get(c))),                        color: PALETTE[1] },
          { label: 'School-based VET',      data: codes.map(c => { const v = val(mSw.get(c)); return v == null ? null : Math.max(0, 100 - v); }), color: PALETTE[0] },
        ], { unit: '%', max: 100 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── B3: Tertiary Entry & Profile ──────────────────────────────────────────

  B3: {
    title: 'Tertiary Entry & Profile',
    subtitle: 'How many people enter tertiary education for the first time, ' +
      'and what does the student body look like? ' +
      'Explore entry rates, part-time participation, and the public/private balance of institutions.',
    render() {
      return `
      <div class="panel-grid">
        ${panel({
          id: 'b3-entry', kicker: 'Entry Rates',
          title: 'First-time tertiary entry rates by country',
          note: 'First-time new entrants as a share of the same-age population (%), bachelor\'s level',
          source: SRC + ' — first_time_tert',
          controls: pbtnGroup('b3-entry-lev',
            [
              ['ISCED11_6', 'Bachelor\'s level'],
              ['ISCED11_5', 'Short-cycle tertiary'],
              ['ISCED11_7', 'Master\'s level'],
            ],
            'ISCED11_6'),
        })}
        ${panel({
          id: 'b3-ptft', kicker: 'Part-time Study',
          title: 'Share of part-time students at tertiary level',
          note: 'Part-time students as a share of all enrolled tertiary students (%)',
          source: SRC + ' — ptft_share',
          controls: pbtnGroup('b3-ptft-lev',
            [
              ['ISCED11_6', 'Bachelor\'s level'],
              ['ISCED11_7', 'Master\'s level'],
              ['ISCED11_8', 'Doctoral level'],
            ],
            'ISCED11_6'),
        })}
      </div>
      ${panel({
        id: 'b3-inst', kicker: 'Institution Type',
        title: 'Public vs private institution enrolment at tertiary level',
        note: 'Share of tertiary students enrolled in public and private institutions (%)',
        source: SRC + ' — inst_share',
        controls: pbtnGroup('b3-inst-lev',
          [
            ['ISCED11_6', "Bachelor's level"],
            ['ISCED11_7', "Master's level"],
            ['ISCED11_8', 'Doctoral level'],
          ],
          'ISCED11_6'),
      })}`;
    },
    async load() {
      await Promise.allSettled([this._entry(), this._ptft(), this._inst()]);
    },
    async _entry() {
      const id = 'b3-entry';
      loader(id, true);
      try {
        // first_time_tert: EDUCATION_LEV (3) — toggled; MEASURE (2) — pin NENT (new entrants)
        // MOBILITY (2) — pin _T; SEX (3) — pin _T; AGE pinned _T
        const lev = param('b3-entry-lev', 'ISCED11_6');
        const rows = await fetchData('first_time_tert', {
          EDUCATION_LEV: lev,
          MEASURE: 'NENT',
          MOBILITY: '_T',
          SEX: '_T',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r) }));
        barH('ch-' + id, items, { unit: '%', decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _ptft() {
      const id = 'b3-ptft';
      loader(id, true);
      try {
        // ptft_share: EDUCATION_LEV (12) — toggled; INTENSITY (2: FT/PT) — pin PT
        // SEX (3) — pin _T; AGE pinned _T; UNIT_MEASURE pinned PT_ST
        const lev = param('b3-ptft-lev', 'ISCED11_6');
        const rows = await fetchData('ptft_share', {
          EDUCATION_LEV: lev,
          INTENSITY: 'PT',
          SEX: '_T',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r) }));
        barH('ch-' + id, items, { unit: '%', max: 100, decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _inst() {
      const id = 'b3-inst';
      loader(id, true);
      try {
        // inst_share: EDUCATION_LEV (44, truncated in digest) — use toggled tertiary levels
        // ISCED11_6 (bachelor's), ISCED11_7 (master's), ISCED11_8 (doctoral) confirmed present
        // MEASURE (2) — pin ENRL; INST_TYPE_EDU (5) — fetch PUB and PRIV
        // SEX (3) — pin _T; AGE pinned _T; UNIT_MEASURE pinned PT_ST
        const lev = param('b3-inst-lev', 'ISCED11_6');
        const [rPub, rPriv] = await Promise.all([
          fetchData('inst_share', {
            EDUCATION_LEV: lev,
            MEASURE: 'ENRL',
            INST_TYPE_EDU: 'INST_EDU_PUB',
            SEX: '_T',
          }, { start: '2015' }),
          fetchData('inst_share', {
            EDUCATION_LEV: lev,
            MEASURE: 'ENRL',
            INST_TYPE_EDU: 'INST_EDU_PRIV',
            SEX: '_T',
          }, { start: '2015' }),
        ]);
        const mPub  = latestByArea(rPub);
        const mPriv = latestByArea(rPriv);

        const allCodes = [...new Set([...mPub.keys(), ...mPriv.keys()])];
        const sorted   = sortItems(allCodes.map(code => ({ code, value: val(mPub.get(code)) })));
        const labels   = sorted.map(i => areaLabel(i.code));
        const codes    = sorted.map(i => i.code);

        stackedH('ch-' + id, labels, [
          { label: 'Public institutions',  data: codes.map(c => val(mPub.get(c))),  color: PALETTE[0] },
          { label: 'Private institutions', data: codes.map(c => val(mPriv.get(c))), color: PALETTE[2] },
        ], { unit: '%', max: 100 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── B4: Fields of Study ───────────────────────────────────────────────────

  B4: {
    title: 'Fields of Study',
    subtitle: 'What do students study at tertiary level, and how does gender shape those choices? ' +
      'See the distribution of new entrants by broad field, and compare the share of women ' +
      'entering each field across countries.',
    render() {
      return `
      ${panel({
        id: 'b4-field', kicker: 'Field Distribution',
        title: 'New tertiary entrants by field of study — highlight country vs OECD',
        note: 'Share of new entrants in each broad field of study, tertiary education (%)',
        source: SRC + ' — field_share',
      })}
      ${panel({
        id: 'b4-gender', kicker: 'Gender & Field',
        title: 'Share of women among new tertiary entrants by field',
        note: 'Female share of new entrants (%) — by tertiary level for the highlight country, or bachelor\'s level across countries',
        source: SRC + ' — gender_share',
        controls: pbtnGroup('b4-gender-view',
          [['country', 'Highlight country'], ['oecd', 'All countries']],
          'country'),
      })}`;
    },
    async load() {
      await Promise.allSettled([this._field(), this._gender()]);
    },
    async _field() {
      const id = 'b4-field';
      loader(id, true);
      try {
        // field_share: EDUCATION_LEV (9) — pin ISCED11_5T8 (tertiary total)
        // MEASURE (2) — pin NENT; EDUCATION_FIELD (13) — wildcard to get all fields
        // MOBILITY (2) — pin _T; SEX (2: F/M only) — fetch both then combine; AGE pinned _T
        // NOTE: field_share SEX dim only has F and M (no _T) — must fetch both and sum
        // Fetch for highlight country and OECD (if available), all fields, both sexes combined via sum
        const [rF, rM] = await Promise.all([
          fetchData('field_share', {
            REF_AREA: [state.country, 'OECD'],
            EDUCATION_LEV: 'ISCED11_5T8',
            MEASURE: 'NENT',
            MOBILITY: '_T',
            SEX: 'F',
          }, { start: '2015' }),
          fetchData('field_share', {
            REF_AREA: [state.country, 'OECD'],
            EDUCATION_LEV: 'ISCED11_5T8',
            MEASURE: 'NENT',
            MOBILITY: '_T',
            SEX: 'M',
          }, { start: '2015' }),
        ]);

        // Combine F+M rows for the highlight country — latest year per field, then average share
        // Since unit is PT_ST_SUB (% within same sex subgroup), pick highlight country female shares
        // and display female share by field (most informative single-sex view)
        // Actually, for the "distribution by field" chart we want total (sex-combined).
        // PT_ST_SUB means: share of female new entrants in field X out of all female new entrants.
        // So F and M shares for a given field sum correctly to represent the total distribution.
        // We average F and M share as a proxy for total (they each sum to 100 within sex).
        // A cleaner approach: use gender_share NENT for totals per field across countries,
        // but gender_share has EDUCATION_FIELD pinned to _T.
        // Best approach: show female and male distributions as a grouped bar per field.

        // Build per-field latest values for the highlight country
        const byFieldF = new Map();
        for (const r of rF) {
          if (r.REF_AREA !== state.country) continue;
          const fld = r.EDUCATION_FIELD;
          if (!fld || fld === '_T') continue;
          const prev = byFieldF.get(fld);
          if (!prev || r.TIME_PERIOD > prev.TIME_PERIOD) byFieldF.set(fld, r);
        }
        const byFieldM = new Map();
        for (const r of rM) {
          if (r.REF_AREA !== state.country) continue;
          const fld = r.EDUCATION_FIELD;
          if (!fld || fld === '_T') continue;
          const prev = byFieldM.get(fld);
          if (!prev || r.TIME_PERIOD > prev.TIME_PERIOD) byFieldM.set(fld, r);
        }

        // OECD comparison
        const byFieldF_oecd = new Map();
        for (const r of rF) {
          if (r.REF_AREA !== 'OECD') continue;
          const fld = r.EDUCATION_FIELD;
          if (!fld || fld === '_T') continue;
          const prev = byFieldF_oecd.get(fld);
          if (!prev || r.TIME_PERIOD > prev.TIME_PERIOD) byFieldF_oecd.set(fld, r);
        }
        const byFieldM_oecd = new Map();
        for (const r of rM) {
          if (r.REF_AREA !== 'OECD') continue;
          const fld = r.EDUCATION_FIELD;
          if (!fld || fld === '_T') continue;
          const prev = byFieldM_oecd.get(fld);
          if (!prev || r.TIME_PERIOD > prev.TIME_PERIOD) byFieldM_oecd.set(fld, r);
        }

        // All fields present in either sex for the highlight country
        const allFields = [...new Set([...byFieldF.keys(), ...byFieldM.keys()])];
        if (!allFields.length) {
          error(id, 'No field-of-study data for ' + areaLabel(state.country));
          return;
        }

        // Compute average (F+M)/2 share per field for highlight country and OECD
        const avg = (fMap, mMap, fld) => {
          const f = val(fMap.get(fld));
          const m = val(mMap.get(fld));
          if (f == null && m == null) return null;
          if (f == null) return m;
          if (m == null) return f;
          return (f + m) / 2;
        };

        // Sort fields by highlight country total desc; use a label from the row
        const fieldLabel = fld => {
          const r = byFieldF.get(fld) || byFieldM.get(fld);
          return r ? (r.EDUCATION_FIELD_LABEL || fld) : fld;
        };

        // Exclude _T (total) and broad aggregate F05T07 to avoid overlap; keep major fields
        const filteredFields = allFields
          .filter(fld => fld !== 'F05T07') // F05 and F07 listed separately
          .sort((a, b) => (avg(byFieldF, byFieldM, b) || 0) - (avg(byFieldF, byFieldM, a) || 0));

        const labels = filteredFields.map(fieldLabel);
        const countryData = filteredFields.map(fld => avg(byFieldF, byFieldM, fld));
        const oecdData    = filteredFields.map(fld => avg(byFieldF_oecd, byFieldM_oecd, fld));
        const hasOecd     = oecdData.some(v => v != null);

        const series = [
          { label: areaLabel(state.country), data: countryData, color: '#E87722' },
        ];
        if (hasOecd) series.push({ label: 'OECD average', data: oecdData, color: '#003865' });

        groupedH('ch-' + id, labels, series, { unit: '%', decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _gender() {
      const id = 'b4-gender';
      loader(id, true);
      try {
        // gender_share: EDUCATION_LEV (21) — pin ISCED11_5T8; MEASURE (3) — pin NENT
        // EDUCATION_FIELD pinned _T; MOBILITY (2) — pin _T; SEX (2: F/M) — pin F
        // UNIT_MEASURE pinned PT_ST = % of students (female share of total)
        const view = param('b4-gender-view', 'country');
        const areas = view === 'oecd' ? ['OECD'] : [state.country];

        // gender_share has EDUCATION_FIELD pinned _T — so we get one row per country per level.
        // For a field-breakdown of female share, use gender_share by EDUCATION_LEV instead.
        // Show female share by education level: ISCED11_5 (short-cycle), ISCED11_6 (bachelor's),
        // ISCED11_7 (master's), ISCED11_8 (doctoral)
        const levels = ['ISCED11_5', 'ISCED11_6', 'ISCED11_7', 'ISCED11_8'];
        const levelLabels = ['Short-cycle tertiary', "Bachelor's", "Master's", 'Doctoral'];

        // Fetch female share for all countries across 4 tertiary levels
        const fetches = levels.map(lev =>
          fetchData('gender_share', {
            EDUCATION_LEV: lev,
            MEASURE: 'NENT',
            MOBILITY: '_T',
            SEX: 'F',
          }, { start: '2015' })
        );
        const results = await Promise.all(fetches);
        const maps = results.map(r => latestByArea(r));

        if (view === 'country') {
          // Bar per level for the highlight country
          const items = levels.map((lev, i) => ({
            code: lev,
            label: levelLabels[i],
            value: val(maps[i].get(state.country)),
          })).filter(x => x.value != null);
          if (!items.length) {
            error(id, 'No data for ' + areaLabel(state.country));
            return;
          }
          barH('ch-' + id, items, { unit: '%', max: 100, decimals: 1 });
        } else {
          // Cross-country view: the ISCED11_5T8 aggregate has NO data in gender_share —
          // use bachelor's level (ISCED11_6), the broadest single level with full coverage.
          const rowsTot = await fetchData('gender_share', {
            EDUCATION_LEV: 'ISCED11_6',
            MEASURE: 'NENT',
            MOBILITY: '_T',
            SEX: 'F',
          }, { start: '2015' });
          const mTot = latestByArea(rowsTot);
          const items = [...mTot.entries()].map(([code, r]) => ({ code, value: val(r) }));
          barH('ch-' + id, items, { unit: '%', max: 100, decimals: 1 });
        }
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── B5: International Student Mobility ────────────────────────────────────

  B5: {
    title: 'International Student Mobility',
    subtitle: 'How mobile are tertiary students across borders? ' +
      'See which countries attract the most international students, ' +
      'how many national students study abroad, and where mobile students in ' +
      'the highlight country come from.',
    render() {
      return `
      <div class="panel-grid">
        ${panel({
          id: 'b5-inbound', kicker: 'Inbound Mobility',
          title: 'Mobile students as a share of enrolment by country',
          note: 'International/mobile students as % of all students enrolled at that level',
          source: SRC + ' — mobile_share',
          controls: pbtnGroup('b5-inbound-lev',
            [
              ['ISCED11_6', "Bachelor's"],
              ['ISCED11_7', "Master's"],
              ['ISCED11_8', 'Doctoral'],
              ['ISCED11_5', 'Short-cycle'],
            ],
            'ISCED11_6'),
        })}
        ${panel({
          id: 'b5-abroad', kicker: 'Outbound Mobility',
          title: 'National students enrolled abroad by country',
          note: 'Students enrolled abroad as % of total national tertiary students',
          source: SRC + ' — students_abroad',
        })}
      </div>
      ${panel({
        id: 'b5-origin', kicker: 'Origin of Mobile Students',
        title: 'Where mobile students in the highlight country come from',
        note: 'Top 10 countries of origin of mobile students enrolled at tertiary level (%)',
        source: SRC + ' — mobile_origin',
      })}`;
    },
    async load() {
      await Promise.allSettled([this._inbound(), this._abroad(), this._origin()]);
    },
    async _inbound() {
      const id = 'b5-inbound';
      loader(id, true);
      try {
        // mobile_share: the ISCED11_5T7 tertiary aggregate has NO data — only single
        // levels do. EDUCATION_LEV toggled (bachelor's default); MEASURE (3) — pin ENRL;
        // MOBILITY pinned MOB; SEX (3) — pin _T; AGE pinned _T
        const lev = param('b5-inbound-lev', 'ISCED11_6');
        const rows = await fetchData('mobile_share', {
          EDUCATION_LEV: lev,
          MEASURE: 'ENRL',
          SEX: '_T',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r) }));
        barH('ch-' + id, items, { unit: '%', decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _abroad() {
      const id = 'b5-abroad';
      loader(id, true);
      try {
        // students_abroad: all dims pinned in the digest — no filters needed beyond flow key
        const rows = await fetchData('students_abroad', {}, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r) }));
        barH('ch-' + id, items, { unit: '%', decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _origin() {
      const id = 'b5-origin';
      loader(id, true);
      try {
        // mobile_origin: REF_AREA = destination (highlight country); ORIGIN (226) = source country
        // All other dims pinned; pin REF_AREA to state.country; wildcard ORIGIN to get all sources
        const rows = await fetchData('mobile_origin', {
          REF_AREA: state.country,
        }, { start: '2015' });

        // mobile_origin: each row has REF_AREA = highlight country, ORIGIN = source country.
        // ORIGIN mixes countries (ISO-3) with aggregates — W=World (=100%), one-letter
        // continents (S=Asia, E=Europe…), A9=Latin America, W_O_X=unspecified. Keep only
        // real countries or the aggregates bury them.
        const byOrigin = new Map();
        for (const r of rows) {
          const orig = r.ORIGIN;
          if (!orig || !/^[A-Z]{3}$/.test(orig)) continue;
          const prev = byOrigin.get(orig);
          if (!prev || r.TIME_PERIOD > prev.TIME_PERIOD) byOrigin.set(orig, r);
        }

        const items = [...byOrigin.entries()]
          .map(([orig, r]) => ({
            code: orig,
            label: r.ORIGIN_LABEL || orig,
            value: val(r),
          }))
          .filter(i => i.value != null && i.value > 0)
          .sort((a, b) => b.value - a.value)
          .slice(0, 10);

        if (!items.length) {
          error(id, 'No origin data available for ' + areaLabel(state.country));
          return;
        }

        barH('ch-' + id, items, { unit: '%', decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

};
