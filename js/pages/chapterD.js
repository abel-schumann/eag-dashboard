// Chapter D — Teachers and the Teaching Environment
import { fetchData, val, latestByArea, byYear } from '../sdmx.js';
import { barH, groupedH, stackedH, line, areaLabel, sortItems, PALETTE } from '../charts.js';
import { state, panel, loader, error, pbtnGroup, param } from '../ui.js';

const SRC = 'OECD Education at a Glance, OECD Data Explorer (live SDMX query)';

// ── D1: Class Size & Student–Teacher Ratios ──────────────────────────────────

export const pages = {

  D1: {
    title: 'Class Size & Student–Teacher Ratios',
    subtitle: 'How many students share a classroom or teacher? ' +
      'Explore average class sizes and student-to-teacher ratios across OECD countries, ' +
      'from primary to tertiary education.',
    render() {
      return `
      <div class="panel-grid">
        ${panel({
          id: 'd1-cls', kicker: 'Class Size',
          title: 'Average class size by country',
          note: 'Students per class, all educational institutions',
          source: SRC + ' — class_size',
          controls: pbtnGroup('d1-cls-lev',
            [['ISCED11_1', 'Primary'], ['ISCED11_2', 'Lower secondary']],
            'ISCED11_1'),
        })}
        ${panel({
          id: 'd1-str', kicker: 'Student–Teacher Ratio',
          title: 'Students per teaching staff by country',
          note: 'Students per teacher, all educational institutions',
          source: SRC + ' — stu_teacher_ratio',
          controls: pbtnGroup('d1-str-lev',
            [['ISCED11_1', 'Primary'], ['ISCED11_2', 'Lower secondary'], ['ISCED11_5T8', 'Tertiary']],
            'ISCED11_1'),
        })}
      </div>`;
    },
    async load() {
      await Promise.allSettled([this._cls(), this._str()]);
    },
    async _cls() {
      const id = 'd1-cls';
      loader(id, true);
      try {
        const lev = param('d1-cls-lev', 'ISCED11_1');
        const rows = await fetchData('class_size', {
          EDUCATION_LEV: lev,
          INST_TYPE_EDU: 'INST_EDU',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r) }));
        barH('ch-' + id, items, { unit: 'students/class', decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _str() {
      const id = 'd1-str';
      loader(id, true);
      try {
        const lev = param('d1-str-lev', 'ISCED11_1');
        const rows = await fetchData('stu_teacher_ratio', {
          EDUCATION_LEV: lev,
          INST_TYPE_EDU: 'INST_EDU',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r) }));
        barH('ch-' + id, items, { unit: 'students/teacher', decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── D2: The Teaching Workforce ─────────────────────────────────────────────

  D2: {
    title: 'The Teaching Workforce',
    subtitle: 'Who teaches in OECD countries? ' +
      'See the share of female teachers and the age profile of the profession ' +
      'across education levels.',
    render() {
      return `
      ${panel({
        id: 'd2-fem', kicker: 'Gender',
        title: 'Share of female teachers by country',
        note: 'Female teachers as a share of all teachers (%)',
        source: SRC + ' — teacher_gender',
        controls: pbtnGroup('d2-fem-lev',
          [
            ['ISCED11_1',   'Primary'],
            ['ISCED11_2',   'Lower secondary'],
            ['ISCED11_3',   'Upper secondary'],
            ['ISCED11_5T8', 'Tertiary'],
          ],
          'ISCED11_1'),
      })}
      ${panel({
        id: 'd2-age', kicker: 'Age Profile',
        title: 'Teacher age composition by country',
        note: 'Share of teachers in each age group (% of total), primary level',
        source: SRC + ' — teacher_age',
        controls: pbtnGroup('d2-age-lev',
          [
            ['ISCED11_1', 'Primary'],
            ['ISCED11_2', 'Lower secondary'],
            ['ISCED11_3', 'Upper secondary'],
          ],
          'ISCED11_1'),
      })}`;
    },
    async load() {
      await Promise.allSettled([this._fem(), this._age()]);
    },
    async _fem() {
      const id = 'd2-fem';
      loader(id, true);
      try {
        const lev = param('d2-fem-lev', 'ISCED11_1');
        // teacher_gender: SEX has 2 codes (F/M) — must pin SEX=F; AGE has 14 codes — pin AGE=_T
        const rows = await fetchData('teacher_gender', {
          EDUCATION_LEV: lev,
          SEX: 'F',
          AGE: '_T',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r) }));
        barH('ch-' + id, items, { unit: '%', max: 100, decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _age() {
      const id = 'd2-age';
      loader(id, true);
      try {
        const lev = param('d2-age-lev', 'ISCED11_1');
        // teacher_age: SEX has 3 codes — pin _T; AGE has 13 codes — fetch 3 bands
        // Use Y_LT30 (<30), Y30T49 (30–49), Y_GE50 (50+) — clean non-overlapping grouping
        const [rLt30, r3049, rGe50] = await Promise.all([
          fetchData('teacher_age', { EDUCATION_LEV: lev, SEX: '_T', AGE: 'Y_LT30' }, { start: '2015' }),
          fetchData('teacher_age', { EDUCATION_LEV: lev, SEX: '_T', AGE: 'Y30T49' }, { start: '2015' }),
          fetchData('teacher_age', { EDUCATION_LEV: lev, SEX: '_T', AGE: 'Y_GE50' }, { start: '2015' }),
        ]);
        const mLt30 = latestByArea(rLt30);
        const m3049 = latestByArea(r3049);
        const mGe50 = latestByArea(rGe50);

        // Build country list sorted by share of 50+ desc (most aged workforce first)
        const allCodes = [...new Set([...mGe50.keys(), ...m3049.keys(), ...mLt30.keys()])];
        const sorted = sortItems(
          allCodes.map(code => ({ code, value: val(mGe50.get(code)) }))
        );
        const labels = sorted.map(i => areaLabel(i.code));
        const codes  = sorted.map(i => i.code);

        stackedH('ch-' + id, labels, [
          { label: 'Under 30',  data: codes.map(c => val(mLt30.get(c))), color: PALETTE[0] },
          { label: '30–49', data: codes.map(c => val(m3049.get(c))), color: PALETTE[2] },
          { label: '50 and over', data: codes.map(c => val(mGe50.get(c))), color: PALETTE[3] },
        ], { unit: '%', max: 100 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── D3: Teachers' Salaries ─────────────────────────────────────────────────

  D3: {
    title: 'Teachers’ Salaries',
    subtitle: 'What do teachers earn? ' +
      'Compare statutory salaries at career stages, actual earnings, ' +
      'pay relative to other graduates, and long-run salary trends.',
    render() {
      return `
      <div class="panel-grid">
        ${panel({
          id: 'd3-sta', kicker: 'Statutory Salaries',
          title: 'Statutory salary by career stage',
          note: 'USD PPP, lower secondary general education, most prevalent qualification',
          source: SRC + ' — sal_statutory',
        })}
        ${panel({
          id: 'd3-act', kicker: 'Actual Salaries',
          title: 'Actual teacher salaries by country',
          note: 'USD PPP, teachers aged 25–64, public institutions',
          source: SRC + ' — sal_actual',
          controls: pbtnGroup('d3-act-lev',
            [
              ['ISCED11_1',  'Primary'],
              ['ISCED11_24', 'Lower secondary'],
              ['ISCED11_34', 'Upper secondary'],
            ],
            'ISCED11_24'),
        })}
      </div>
      <div class="panel-grid">
        ${panel({
          id: 'd3-rel', kicker: 'Relative Pay',
          title: 'Actual teacher pay relative to tertiary-educated workers',
          note: 'Ratio vs full-time tertiary graduates, lower secondary, teachers aged 25–64',
          source: SRC + ' — sal_act_rel',
        })}
        ${panel({
          id: 'd3-trend', kicker: 'Salary Trend',
          title: 'Statutory salary trend since 2000',
          note: 'Index (2015 = 100), lower secondary, after 15 years — highlight country vs OECD',
          source: SRC + ' — sal_trend_sta',
        })}
      </div>`;
    },
    async load() {
      await Promise.allSettled([
        this._sta(), this._act(), this._rel(), this._trend(),
      ]);
    },
    async _sta() {
      const id = 'd3-sta';
      loader(id, true);
      try {
        // sal_statutory: PERS_QUAL_LEV (6 codes) — pin TYP; PERS_EXP_LEV (4 codes) — fetch 3
        // UNIT_MEASURE (2 codes) — pin USD_PPP; EDUCATION_LEV (4 codes) — pin ISCED11_24
        const [rExp0, rExp15, rExpMax] = await Promise.all([
          fetchData('sal_statutory', {
            UNIT_MEASURE: 'USD_PPP', EDUCATION_LEV: 'ISCED11_24',
            PERS_QUAL_LEV: 'TYP', PERS_EXP_LEV: 'EXP0',
          }, { start: '2015' }),
          fetchData('sal_statutory', {
            UNIT_MEASURE: 'USD_PPP', EDUCATION_LEV: 'ISCED11_24',
            PERS_QUAL_LEV: 'TYP', PERS_EXP_LEV: 'EXP15',
          }, { start: '2015' }),
          fetchData('sal_statutory', {
            UNIT_MEASURE: 'USD_PPP', EDUCATION_LEV: 'ISCED11_24',
            PERS_QUAL_LEV: 'TYP', PERS_EXP_LEV: 'EXPMAX',
          }, { start: '2015' }),
        ]);
        const m0    = latestByArea(rExp0);
        const m15   = latestByArea(rExp15);
        const mMax  = latestByArea(rExpMax);

        const allCodes = [...new Set([...m0.keys(), ...m15.keys(), ...mMax.keys()])];
        const sorted   = sortItems(allCodes.map(code => ({ code, value: val(m15.get(code)) })));
        const labels   = sorted.map(i => areaLabel(i.code));
        const codes    = sorted.map(i => i.code);

        groupedH('ch-' + id, labels, [
          { label: 'Starting salary',    data: codes.map(c => val(m0.get(c))),   color: PALETTE[0] },
          { label: 'After 15 years',     data: codes.map(c => val(m15.get(c))),  color: PALETTE[1] },
          { label: 'Top of scale',       data: codes.map(c => val(mMax.get(c))), color: PALETTE[2] },
        ], { unit: 'USD PPP', decimals: 0 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _act() {
      const id = 'd3-act';
      loader(id, true);
      try {
        // sal_actual: UNIT_MEASURE (2) — pin USD_PPP; AGE (5) — pin Y25T64; SEX (3) — pin _T
        const lev = param('d3-act-lev', 'ISCED11_24');
        const rows = await fetchData('sal_actual', {
          UNIT_MEASURE: 'USD_PPP',
          EDUCATION_LEV: lev,
          AGE: 'Y25T64',
          SEX: '_T',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items  = [...latest.entries()].map(([code, r]) => ({ code, value: val(r) }));
        barH('ch-' + id, items, { unit: 'USD PPP', decimals: 0 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _rel() {
      const id = 'd3-rel';
      loader(id, true);
      try {
        // sal_act_rel: MEASURE (2) — pin SAL_ACT_REL_TER; UNIT_MEASURE (2) — pin FCTR_EARN_FT_TER
        // AGE (5) — pin Y25T64; SEX (3) — pin _T; EDUCATION_LEV (4) — pin ISCED11_24
        const rows = await fetchData('sal_act_rel', {
          MEASURE: 'SAL_ACT_REL_TER',
          UNIT_MEASURE: 'FCTR_EARN_FT_TER',
          EDUCATION_LEV: 'ISCED11_24',
          AGE: 'Y25T64',
          SEX: '_T',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items  = [...latest.entries()].map(([code, r]) => ({ code, value: val(r) }));
        barH('ch-' + id, items, { unit: 'ratio', decimals: 2 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _trend() {
      const id = 'd3-trend';
      loader(id, true);
      try {
        // sal_trend_sta: UNIT_MEASURE (2) — pin IX; PERS_QUAL_LEV (2) — pin TYP_EXP
        // PERS_EXP_LEV (2) — pin EXP15; PRICE_BASE (2) — pin _Z (index is currency-neutral)
        // areas includes OECD and EU25; use state.country + OECD (+ EU25 if in flow areas)
        const areas = [state.country, 'OECD'];
        const rows = await fetchData('sal_trend_sta', {
          REF_AREA: areas,
          UNIT_MEASURE: 'IX',
          EDUCATION_LEV: 'ISCED11_24',
          PERS_QUAL_LEV: 'TYP_EXP',
          PERS_EXP_LEV: 'EXP15',
          PRICE_BASE: '_Z',
        }, { start: '2000' });
        const mine = byYear(rows, state.country);
        const oecd = byYear(rows, 'OECD');
        const years = [...new Set([...mine.years, ...oecd.years])].sort();
        const pick  = s => years.map(y => {
          const i = s.years.indexOf(y);
          return i < 0 ? null : s.values[i];
        });
        line('ch-' + id, years, [
          { label: areaLabel(state.country), data: pick(mine), color: '#E87722' },
          { label: 'OECD average',           data: pick(oecd), color: '#003865' },
        ], { unit: '(index)' });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── D4: School Heads ───────────────────────────────────────────────────────

  D4: {
    title: 'School Heads',
    subtitle: 'What do school principals earn? ' +
      'Explore the statutory salary range and actual pay of school heads ' +
      'across OECD countries and education levels.',
    render() {
      return `
      <div class="panel-grid">
        ${panel({
          id: 'd4-sta', kicker: 'Statutory Salaries',
          title: 'School heads’ statutory salary range',
          note: 'USD PPP, minimum and maximum of scale, public institutions',
          source: SRC + ' — sal_head_sta',
          controls: pbtnGroup('d4-sta-lev',
            [
              ['ISCED11_1',  'Primary'],
              ['ISCED11_24', 'Lower secondary'],
              ['ISCED11_34', 'Upper secondary'],
            ],
            'ISCED11_24'),
        })}
        ${panel({
          id: 'd4-act', kicker: 'Actual Salaries',
          title: 'Actual salaries of school heads by country',
          note: 'USD PPP, school heads aged 25–64, public institutions',
          source: SRC + ' — sal_head_act',
          controls: pbtnGroup('d4-act-lev',
            [
              ['ISCED11_1',  'Primary'],
              ['ISCED11_24', 'Lower secondary'],
              ['ISCED11_34', 'Upper secondary'],
            ],
            'ISCED11_24'),
        })}
      </div>`;
    },
    async load() {
      await Promise.allSettled([this._sta(), this._act()]);
    },
    async _sta() {
      const id = 'd4-sta';
      loader(id, true);
      try {
        // sal_head_sta: MEASURE (2) — pin SAL_STA; UNIT_MEASURE (3) — pin USD_PPP
        // STATISTICAL_OPERATION (3: MAX/MIN/OBS) — fetch MIN and MAX for range
        // PERS_QUAL_LEV: [pinned] MIN; PERS_EXP_LEV: [pinned] _T
        const lev = param('d4-sta-lev', 'ISCED11_24');
        const [rMin, rMax] = await Promise.all([
          fetchData('sal_head_sta', {
            MEASURE: 'SAL_STA', UNIT_MEASURE: 'USD_PPP',
            STATISTICAL_OPERATION: 'MIN',
            EDUCATION_LEV: lev,
          }, { start: '2015' }),
          fetchData('sal_head_sta', {
            MEASURE: 'SAL_STA', UNIT_MEASURE: 'USD_PPP',
            STATISTICAL_OPERATION: 'MAX',
            EDUCATION_LEV: lev,
          }, { start: '2015' }),
        ]);
        const mMin = latestByArea(rMin);
        const mMax = latestByArea(rMax);

        const allCodes = [...new Set([...mMin.keys(), ...mMax.keys()])];
        const sorted   = sortItems(allCodes.map(code => ({ code, value: val(mMax.get(code)) })));
        const labels   = sorted.map(i => areaLabel(i.code));
        const codes    = sorted.map(i => i.code);

        groupedH('ch-' + id, labels, [
          { label: 'Minimum of scale', data: codes.map(c => val(mMin.get(c))), color: PALETTE[0] },
          { label: 'Maximum of scale', data: codes.map(c => val(mMax.get(c))), color: PALETTE[1] },
        ], { unit: 'USD PPP', decimals: 0 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _act() {
      const id = 'd4-act';
      loader(id, true);
      try {
        // sal_head_act: UNIT_MEASURE (2) — pin USD_PPP; AGE (5) — pin Y25T64; SEX (3) — pin _T
        const lev = param('d4-act-lev', 'ISCED11_24');
        const rows = await fetchData('sal_head_act', {
          UNIT_MEASURE: 'USD_PPP',
          EDUCATION_LEV: lev,
          AGE: 'Y25T64',
          SEX: '_T',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items  = [...latest.entries()].map(([code, r]) => ({ code, value: val(r) }));
        barH('ch-' + id, items, { unit: 'USD PPP', decimals: 0 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── D5: Teaching & Instruction Time ───────────────────────────────────────

  D5: {
    title: 'Teaching & Instruction Time',
    subtitle: 'How many hours do teachers teach and students learn? ' +
      'Explore statutory and actual teaching hours, total instruction time, ' +
      'and how time is split across subjects.',
    render() {
      return `
      <div class="panel-grid">
        ${panel({
          id: 'd5-sta', kicker: 'Statutory Teaching Time',
          title: 'Statutory net teaching hours per year',
          note: 'Hours per year, public institutions',
          source: SRC + ' — teach_time_sta',
          controls: pbtnGroup('d5-sta-lev',
            [
              ['ISCED11_1',  'Primary'],
              ['ISCED11_24', 'Lower secondary'],
              ['ISCED11_34', 'Upper secondary'],
            ],
            'ISCED11_1'),
        })}
        ${panel({
          id: 'd5-act', kicker: 'Actual Teaching Time',
          title: 'Actual teaching hours per year',
          note: 'Hours per year, public institutions',
          source: SRC + ' — teach_time_act',
          controls: pbtnGroup('d5-act-lev',
            [
              ['ISCED11_1',  'Primary'],
              ['ISCED11_24', 'Lower secondary'],
              ['ISCED11_34', 'Upper secondary'],
            ],
            'ISCED11_1'),
        })}
      </div>
      ${panel({
        id: 'd5-instr', kicker: 'Instruction Time',
        title: 'Compulsory instruction time — primary vs lower secondary',
        note: 'Hours per year, compulsory curriculum, public institutions',
        source: SRC + ' — instr_time',
      })}
      ${panel({
        id: 'd5-subj', kicker: 'Subjects',
        title: 'Instruction time by subject — highlight country, primary level',
        note: '% of compulsory instruction time, public institutions',
        source: SRC + ' — instr_time_subj',
      })}`;
    },
    async load() {
      await Promise.allSettled([
        this._sta(), this._act(), this._instr(), this._subj(),
      ]);
    },
    async _sta() {
      const id = 'd5-sta';
      loader(id, true);
      try {
        // teach_time_sta: MEASURE (3) — pin WKT_STA_TCH; UNIT_MEASURE (3) — pin H_Y
        // EDUCATION_LEV (6 codes) — toggle; all other dims single-code (auto-pinned)
        const lev = param('d5-sta-lev', 'ISCED11_1');
        const rows = await fetchData('teach_time_sta', {
          MEASURE: 'WKT_STA_TCH',
          UNIT_MEASURE: 'H_Y',
          EDUCATION_LEV: lev,
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items  = [...latest.entries()].map(([code, r]) => ({ code, value: val(r) }));
        barH('ch-' + id, items, { unit: 'hrs/yr', decimals: 0 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _act() {
      const id = 'd5-act';
      loader(id, true);
      try {
        // teach_time_act: all dims single-code except EDUCATION_LEV (6 codes)
        const lev = param('d5-act-lev', 'ISCED11_1');
        const rows = await fetchData('teach_time_act', {
          EDUCATION_LEV: lev,
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items  = [...latest.entries()].map(([code, r]) => ({ code, value: val(r) }));
        barH('ch-' + id, items, { unit: 'hrs/yr', decimals: 0 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _instr() {
      const id = 'd5-instr';
      loader(id, true);
      try {
        // instr_time: UNIT_MEASURE (2) — pin H_Y; EDUCATION_LEV (4) — fetch 2 levels
        // SUBJ_TYPE (3) — pin COMPUL; AGE: [pinned] _Z
        const [rPri, rLow] = await Promise.all([
          fetchData('instr_time', {
            UNIT_MEASURE: 'H_Y',
            EDUCATION_LEV: 'ISCED11_1',
            SUBJ_TYPE: 'COMPUL',
          }, { start: '2015' }),
          fetchData('instr_time', {
            UNIT_MEASURE: 'H_Y',
            EDUCATION_LEV: 'ISCED11_24',
            SUBJ_TYPE: 'COMPUL',
          }, { start: '2015' }),
        ]);
        const mPri = latestByArea(rPri);
        const mLow = latestByArea(rLow);

        const allCodes = [...new Set([...mPri.keys(), ...mLow.keys()])];
        const sorted   = sortItems(allCodes.map(code => ({ code, value: val(mPri.get(code)) })));
        const labels   = sorted.map(i => areaLabel(i.code));
        const codes    = sorted.map(i => i.code);

        groupedH('ch-' + id, labels, [
          { label: 'Primary',         data: codes.map(c => val(mPri.get(c))), color: PALETTE[0] },
          { label: 'Lower secondary', data: codes.map(c => val(mLow.get(c))), color: PALETTE[1] },
        ], { unit: 'hrs/yr', decimals: 0 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _subj() {
      const id = 'd5-subj';
      loader(id, true);
      try {
        // instr_time_subj: all dims single-code except EDUCATION_LEV (2) and SUBJ_TYPE (17)
        // Fetch for highlight country, primary level, all subjects (wildcard SUBJ_TYPE)
        const rows = await fetchData('instr_time_subj', {
          REF_AREA: state.country,
          EDUCATION_LEV: 'ISCED11_1',
        }, { start: '2015' });

        // latestByArea keys on REF_AREA, but here all rows share one country.
        // Group by SUBJ_TYPE and pick the most recent year per subject.
        const bySubj = new Map();
        for (const r of rows) {
          if (val(r) === null) continue;
          const subj = r.SUBJ_TYPE;
          const prev = bySubj.get(subj);
          if (!prev || r.TIME_PERIOD > prev.TIME_PERIOD) bySubj.set(subj, r);
        }

        // Build items sorted descending by value; exclude NCOMPUL (non-compulsory)
        const items = [...bySubj.entries()]
          .filter(([subj]) => subj !== 'NCOMPUL' && subj !== 'FXTM' && subj !== 'OSTU' && subj !== 'OSCH')
          .map(([subj, r]) => ({
            code: subj,
            label: r.SUBJ_TYPE_LABEL || subj,
            value: val(r),
          }))
          .filter(i => i.value != null && i.value > 0)
          .sort((a, b) => b.value - a.value);

        if (!items.length) {
          error(id, 'No subject data for ' + areaLabel(state.country) + ' at primary level.');
          return;
        }

        barH('ch-' + id, items, { unit: '%', decimals: 1, max: 50 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

};
