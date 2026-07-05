// Chapter C — Financial Resources for Education
import { fetchData, val, latestByArea, byYear } from '../sdmx.js';
import { barH, groupedH, stackedH, line, areaLabel, sortItems, PALETTE } from '../charts.js';
import { state, panel, loader, error, pbtnGroup, param } from '../ui.js';

const SRC = 'OECD Education at a Glance, OECD Data Explorer (live SDMX query)';

// ── C1: Key Finance Indicators ─────────────────────────────────────────────

export const pages = {

  C1: {
    title: 'Key Finance Indicators',
    subtitle: 'A system-wide snapshot of education finance: how much countries spend per student, ' +
      'what share of GDP goes to education, how prominent education is in government budgets, ' +
      'and how the money is allocated between staff and capital investment.',
    render() {
      return `
      <div class="panel-grid">
        ${panel({
          id: 'c1-usd', kicker: 'Spending per Student',
          title: 'Annual expenditure per student (primary to tertiary)',
          note: 'USD PPP, all educational institutions, all sources',
          source: SRC + ' — exp_per_student',
        })}
        ${panel({
          id: 'c1-gdp', kicker: 'Expenditure vs GDP',
          title: 'Expenditure on education as % of GDP',
          note: '% of GDP, all educational institutions',
          source: SRC + ' — exp_gdp',
          controls: pbtnGroup('c1-gdp-src',
            [['_T', 'All sources'], ['S13', 'Public only']],
            '_T'),
        })}
      </div>
      ${panel({
        id: 'c1-trend', kicker: 'Trend',
        title: 'Education spending as % of GDP over time',
        note: '% of GDP, primary to tertiary, all sources',
        source: SRC + ' — exp_gdp',
      })}
      ${panel({
        id: 'c1-gov', kicker: 'Government Budgets',
        title: 'Education as a share of total government expenditure',
        note: '% of general government expenditure, primary to tertiary',
        source: SRC + ' — gov_exp_share',
      })}
      <div class="panel-grid">
        ${panel({
          id: 'c1-staff', kicker: 'Staff Costs',
          title: 'Staff compensation as share of current expenditure',
          note: '% of total current expenditure, all educational institutions',
          source: SRC + ' — exp_staff / exp_cur_cap',
        })}
        ${panel({
          id: 'c1-curcap', kicker: 'Current vs Capital',
          title: 'Current and capital expenditure breakdown',
          note: '% of total expenditure, all educational institutions',
          source: SRC + ' — exp_cur_cap',
        })}
      </div>`;
    },
    async load() {
      await Promise.allSettled([
        this._usd(), this._gdp(), this._trend(), this._gov(),
        this._staff(), this._curcap(),
      ]);
    },
    async _usd() {
      const id = 'c1-usd';
      loader(id, true);
      try {
        // exp_per_student: pin EXP_SOURCE, EXP_DESTINATION, EXPENDITURE_TYPE, PRICE_BASE, UNIT_MEASURE
        const rows = await fetchData('exp_per_student', {
          EDUCATION_LEV: 'ISCED11_1T8',
          EXP_SOURCE: '_T',
          EXP_DESTINATION: 'INST_EDU',
          EXPENDITURE_TYPE: 'DIR_EXP',
          PRICE_BASE: 'V',
          UNIT_MEASURE: 'USD_PPP_ST',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r), year: r.TIME_PERIOD }));
        barH('ch-' + id, items, { unit: 'USD PPP', decimals: 0 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _gdp() {
      const id = 'c1-gdp';
      loader(id, true);
      try {
        // exp_gdp: EXPENDITURE_TYPE, PRICE_BASE, UNIT_MEASURE all pinned; pin EXP_DESTINATION
        const src = param('c1-gdp-src', '_T');
        const rows = await fetchData('exp_gdp', {
          EDUCATION_LEV: 'ISCED11_1T8',
          EXP_SOURCE: src,
          EXP_DESTINATION: 'INST_EDU',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r), year: r.TIME_PERIOD }));
        barH('ch-' + id, items, { unit: '%', decimals: 2, max: 10 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _trend() {
      const id = 'c1-trend';
      loader(id, true);
      try {
        const areas = [...new Set([state.country, state.country2, 'OECD'].filter(Boolean))];
        const rows = await fetchData('exp_gdp', {
          REF_AREA: areas,
          EDUCATION_LEV: 'ISCED11_1T8',
          EXP_SOURCE: '_T',
          EXP_DESTINATION: 'INST_EDU',
        }, { start: '2000' });
        const mine = byYear(rows, state.country);
        const oecd = byYear(rows, 'OECD');
        const cmp  = state.country2 && state.country2 !== state.country ? byYear(rows, state.country2) : null;
        const years = [...new Set([...mine.years, ...oecd.years, ...(cmp ? cmp.years : [])])].sort();
        const pick = s => years.map(y => {
          const i = s.years.indexOf(y);
          return i < 0 ? null : s.values[i];
        });
        line('ch-' + id, years, [
          { label: areaLabel(state.country), data: pick(mine), color: '#E87722' },
          ...(cmp && cmp.years.length ? [{ label: areaLabel(state.country2), data: pick(cmp), color: '#00877A' }] : []),
          { label: 'OECD average', data: pick(oecd), color: '#003865' },
        ], { unit: '%' });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _gov() {
      const id = 'c1-gov';
      loader(id, true);
      try {
        // gov_exp_share: all dims except EDUCATION_LEV are pinned by the flow
        const rows = await fetchData('gov_exp_share', {
          EDUCATION_LEV: 'ISCED11_1T8',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r), year: r.TIME_PERIOD }));
        barH('ch-' + id, items, { unit: '%', decimals: 2, max: 15 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _staff() {
      const id = 'c1-staff';
      loader(id, true);
      try {
        // Compute staff compensation as % of total current expenditure (derived from USD_PPP amounts)
        // exp_staff: EXP_SOURCE pinned _T; pin EXP_DESTINATION, EXPENDITURE_TYPE, PRICE_BASE, UNIT_MEASURE
        // exp_cur_cap: EXP_SOURCE pinned _T; pin EXP_DESTINATION, EXPENDITURE_TYPE, PRICE_BASE, UNIT_MEASURE
        const base = {
          EDUCATION_LEV: 'ISCED11_1T8',
          EXP_SOURCE: '_T',
          EXP_DESTINATION: 'INST_EDU',
          PRICE_BASE: 'V',
          UNIT_MEASURE: 'USD_PPP',
        };
        const [rComp, rCur] = await Promise.all([
          fetchData('exp_staff',   { ...base, EXPENDITURE_TYPE: 'CUR_COMP' }, { start: '2015' }),
          fetchData('exp_cur_cap', { ...base, EXPENDITURE_TYPE: 'CUR' },      { start: '2015' }),
        ]);
        const mComp = latestByArea(rComp);
        const mCur  = latestByArea(rCur);
        const items = [...mComp.keys()].map(code => {
          const comp = val(mComp.get(code)), cur = val(mCur.get(code));
          return { code, value: comp != null && cur ? (comp / cur) * 100 : null };
        }).filter(i => i.value != null);
        barH('ch-' + id, items, { unit: '%', decimals: 1, max: 100 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _curcap() {
      const id = 'c1-curcap';
      loader(id, true);
      try {
        // Compute current vs capital as 100%-stacked split from USD_PPP amounts
        const base = {
          EDUCATION_LEV: 'ISCED11_1T8',
          EXP_SOURCE: '_T',
          EXP_DESTINATION: 'INST_EDU',
          PRICE_BASE: 'V',
          UNIT_MEASURE: 'USD_PPP',
        };
        const [rCur, rCap] = await Promise.all([
          fetchData('exp_cur_cap', { ...base, EXPENDITURE_TYPE: 'CUR' }, { start: '2015' }),
          fetchData('exp_cur_cap', { ...base, EXPENDITURE_TYPE: 'CAP' }, { start: '2015' }),
        ]);
        const mCur = latestByArea(rCur);
        const mCap = latestByArea(rCap);
        const allCodes = [...new Set([...mCur.keys(), ...mCap.keys()])];
        const pct = (a, b) => (a != null && b != null && (a + b)) ? (a / (a + b)) * 100 : null;
        const sorted = sortItems(allCodes.map(code => ({
          code, value: pct(val(mCur.get(code)), val(mCap.get(code))),
        })));
        const codes = sorted.map(i => i.code);
        const labels = codes.map(c => areaLabel(c));
        stackedH('ch-' + id, labels, [
          { label: 'Current expenditure', data: codes.map(c => pct(val(mCur.get(c)), val(mCap.get(c)))), color: PALETTE[0] },
          { label: 'Capital expenditure', data: codes.map(c => pct(val(mCap.get(c)), val(mCur.get(c)))), color: PALETTE[2] },
        ], { unit: '%', max: 100 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── C2: Financing Early Childhood ──────────────────────────────────────────

  C2: {
    title: 'Financing Early Childhood',
    subtitle: 'How much do countries invest in early childhood education, and who pays for it? ' +
      'Compare spending per child in absolute terms and relative to national income, ' +
      'alongside the split between public and private funding.',
    render() {
      return `
      <div class="panel-grid">
        ${panel({
          id: 'c2-usd', kicker: 'Spending per Child',
          title: 'Annual spending per child in early childhood education',
          note: 'USD PPP, all educational institutions, all sources',
          source: SRC + ' — exp_per_student',
        })}
        ${panel({
          id: 'c2-gdpcap', kicker: 'Relative to Income',
          title: 'Spending per child as % of GDP per capita',
          note: '% of GDP per capita, early childhood education',
          source: SRC + ' — exp_per_student',
        })}
      </div>
      ${panel({
        id: 'c2-fund', kicker: 'Funding Sources',
        title: 'Government and private funding of early childhood education',
        note: '% of expenditure — government, private, and international sources',
        source: SRC + ' — fund_source',
      })}`;
    },
    async load() {
      await Promise.allSettled([this._usd(), this._gdpcap(), this._fund()]);
    },
    async _usd() {
      const id = 'c2-usd';
      loader(id, true);
      try {
        const rows = await fetchData('exp_per_student', {
          EDUCATION_LEV: 'ISCED11_0',
          EXP_SOURCE: '_T',
          EXP_DESTINATION: 'INST_EDU',
          EXPENDITURE_TYPE: 'DIR_EXP',
          PRICE_BASE: 'V',
          UNIT_MEASURE: 'USD_PPP_ST',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r), year: r.TIME_PERIOD }));
        barH('ch-' + id, items, { unit: 'USD PPP', decimals: 0 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _gdpcap() {
      const id = 'c2-gdpcap';
      loader(id, true);
      try {
        const rows = await fetchData('exp_per_student', {
          EDUCATION_LEV: 'ISCED11_0',
          EXP_SOURCE: '_T',
          EXP_DESTINATION: 'INST_EDU',
          EXPENDITURE_TYPE: 'DIR_EXP',
          PRICE_BASE: '_Z',
          UNIT_MEASURE: 'PT_B1GQ_POP',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r), year: r.TIME_PERIOD }));
        barH('ch-' + id, items, { unit: '%', decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _fund() {
      const id = 'c2-fund';
      loader(id, true);
      try {
        // fund_source: pin EXP_DESTINATION, UNIT_MEASURE, PRICE_BASE, Q_SHEET (2 codes: _Z/SOURCE)
        const base = {
          EDUCATION_LEV: 'ISCED11_0',
          EXP_DESTINATION: 'INST_EDU',
          UNIT_MEASURE: 'PT_EXP',
          PRICE_BASE: '_Z',
          Q_SHEET: '_Z',
        };
        const [rGov, rPri, rInt] = await Promise.all([
          fetchData('fund_source', { ...base, EXP_SOURCE: 'S13' },         { start: '2015' }),
          fetchData('fund_source', { ...base, EXP_SOURCE: 'S1D_NON_EDU' }, { start: '2015' }),
          fetchData('fund_source', { ...base, EXP_SOURCE: 'S2' },          { start: '2015' }),
        ]);
        const mGov = latestByArea(rGov);
        const mPri = latestByArea(rPri);
        const mInt = latestByArea(rInt);
        const allCodes = [...new Set([...mGov.keys(), ...mPri.keys(), ...mInt.keys()])];
        const sorted = sortItems(allCodes.map(code => ({ code, value: val(mGov.get(code)) })));
        const labels = sorted.map(i => areaLabel(i.code));
        const codes  = sorted.map(i => i.code);
        stackedH('ch-' + id, labels, [
          { label: 'Government',    data: codes.map(c => val(mGov.get(c))), color: PALETTE[0] },
          { label: 'Private',       data: codes.map(c => val(mPri.get(c))), color: PALETTE[1] },
          { label: 'International', data: codes.map(c => val(mInt.get(c))), color: PALETTE[3] },
        ], { unit: '%', max: 100 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── C3: Financing Primary & Lower Secondary ────────────────────────────────

  C3: {
    title: 'Financing Primary & Lower Secondary',
    subtitle: 'How does spending compare across primary and lower secondary education? ' +
      'Explore per-student costs in absolute terms and relative to national income, ' +
      'alongside the split between public and private funding.',
    render() {
      return `
      ${panel({
        id: 'c3-grp', kicker: 'Spending per Student',
        title: 'Annual spending per student — primary vs lower secondary',
        note: 'USD PPP, all educational institutions, all sources',
        source: SRC + ' — exp_per_student',
      })}
      <div class="panel-grid">
        ${panel({
          id: 'c3-pct', kicker: 'Relative to Income',
          title: 'Spending per student as % of GDP per capita',
          note: '% of GDP per capita, all educational institutions',
          source: SRC + ' — exp_per_student',
          controls: pbtnGroup('c3-pct-lev',
            [['ISCED11_1', 'Primary'], ['ISCED11_2', 'Lower secondary']],
            'ISCED11_1'),
        })}
        ${panel({
          id: 'c3-fund', kicker: 'Funding Sources',
          title: 'Government and private funding — primary through post-secondary non-tertiary',
          note: '% of expenditure — government, private, and international sources',
          source: SRC + ' — fund_source',
        })}
      </div>`;
    },
    async load() {
      await Promise.allSettled([this._grp(), this._pct(), this._fund()]);
    },
    async _grp() {
      const id = 'c3-grp';
      loader(id, true);
      try {
        const base = {
          EXP_SOURCE: '_T',
          EXP_DESTINATION: 'INST_EDU',
          EXPENDITURE_TYPE: 'DIR_EXP',
          PRICE_BASE: 'V',
          UNIT_MEASURE: 'USD_PPP_ST',
        };
        const [rPri, rLow] = await Promise.all([
          fetchData('exp_per_student', { ...base, EDUCATION_LEV: 'ISCED11_1' }, { start: '2015' }),
          fetchData('exp_per_student', { ...base, EDUCATION_LEV: 'ISCED11_2' }, { start: '2015' }),
        ]);
        const mPri = latestByArea(rPri);
        const mLow = latestByArea(rLow);
        const allCodes = [...new Set([...mPri.keys(), ...mLow.keys()])];
        const sorted = sortItems(allCodes.map(code => ({ code, value: val(mPri.get(code)) })));
        const labels = sorted.map(i => areaLabel(i.code));
        const codes  = sorted.map(i => i.code);
        groupedH('ch-' + id, labels, [
          { label: 'Primary',         data: codes.map(c => val(mPri.get(c))), color: PALETTE[0] },
          { label: 'Lower secondary', data: codes.map(c => val(mLow.get(c))), color: PALETTE[1] },
        ], { unit: 'USD PPP', decimals: 0 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _pct() {
      const id = 'c3-pct';
      loader(id, true);
      try {
        const lev = param('c3-pct-lev', 'ISCED11_1');
        const rows = await fetchData('exp_per_student', {
          EDUCATION_LEV: lev,
          EXP_SOURCE: '_T',
          EXP_DESTINATION: 'INST_EDU',
          EXPENDITURE_TYPE: 'DIR_EXP',
          PRICE_BASE: '_Z',
          UNIT_MEASURE: 'PT_B1GQ_POP',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r), year: r.TIME_PERIOD }));
        barH('ch-' + id, items, { unit: '%', decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _fund() {
      const id = 'c3-fund';
      loader(id, true);
      try {
        // Use ISCED11_1T4 (primary to post-secondary non-tertiary) for broadest coverage
        const base = {
          EDUCATION_LEV: 'ISCED11_1T4',
          EXP_DESTINATION: 'INST_EDU',
          UNIT_MEASURE: 'PT_EXP',
          PRICE_BASE: '_Z',
          Q_SHEET: '_Z',
        };
        const [rGov, rPri, rInt] = await Promise.all([
          fetchData('fund_source', { ...base, EXP_SOURCE: 'S13' },         { start: '2015' }),
          fetchData('fund_source', { ...base, EXP_SOURCE: 'S1D_NON_EDU' }, { start: '2015' }),
          fetchData('fund_source', { ...base, EXP_SOURCE: 'S2' },          { start: '2015' }),
        ]);
        const mGov = latestByArea(rGov);
        const mPri = latestByArea(rPri);
        const mInt = latestByArea(rInt);
        const allCodes = [...new Set([...mGov.keys(), ...mPri.keys(), ...mInt.keys()])];
        const sorted = sortItems(allCodes.map(code => ({ code, value: val(mGov.get(code)) })));
        const labels = sorted.map(i => areaLabel(i.code));
        const codes  = sorted.map(i => i.code);
        stackedH('ch-' + id, labels, [
          { label: 'Government',    data: codes.map(c => val(mGov.get(c))), color: PALETTE[0] },
          { label: 'Private',       data: codes.map(c => val(mPri.get(c))), color: PALETTE[1] },
          { label: 'International', data: codes.map(c => val(mInt.get(c))), color: PALETTE[3] },
        ], { unit: '%', max: 100 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── C4: Financing Upper Secondary & Vocational ─────────────────────────────

  C4: {
    title: 'Financing Upper Secondary & Vocational',
    subtitle: 'How does spending differ between general and vocational upper secondary programmes? ' +
      'Compare per-student costs for both tracks, spending on post-secondary non-tertiary education, ' +
      'and the breakdown of public and private funding.',
    render() {
      return `
      ${panel({
        id: 'c4-grp', kicker: 'Spending per Student',
        title: 'Annual spending per student — general vs vocational upper secondary',
        note: 'USD PPP, all educational institutions, all sources',
        source: SRC + ' — exp_per_student',
      })}
      <div class="panel-grid">
        ${panel({
          id: 'c4-postsec', kicker: 'Post-Secondary Non-Tertiary',
          title: 'Spending per student in post-secondary non-tertiary education',
          note: 'USD PPP, all educational institutions, all sources',
          source: SRC + ' — exp_per_student',
        })}
        ${panel({
          id: 'c4-fund', kicker: 'Funding Sources',
          title: 'Government and private funding — upper secondary and post-secondary non-tertiary',
          note: '% of expenditure — government, private, and international sources',
          source: SRC + ' — fund_source',
        })}
      </div>`;
    },
    async load() {
      await Promise.allSettled([this._grp(), this._postsec(), this._fund()]);
    },
    async _grp() {
      const id = 'c4-grp';
      loader(id, true);
      try {
        const base = {
          EXP_SOURCE: '_T',
          EXP_DESTINATION: 'INST_EDU',
          EXPENDITURE_TYPE: 'DIR_EXP',
          PRICE_BASE: 'V',
          UNIT_MEASURE: 'USD_PPP_ST',
        };
        const [rGen, rVoc] = await Promise.all([
          fetchData('exp_per_student', { ...base, EDUCATION_LEV: 'ISCED11_34' }, { start: '2015' }),
          fetchData('exp_per_student', { ...base, EDUCATION_LEV: 'ISCED11_35' }, { start: '2015' }),
        ]);
        const mGen = latestByArea(rGen);
        const mVoc = latestByArea(rVoc);
        const allCodes = [...new Set([...mGen.keys(), ...mVoc.keys()])];
        const sorted = sortItems(allCodes.map(code => ({ code, value: val(mGen.get(code)) })));
        const labels = sorted.map(i => areaLabel(i.code));
        const codes  = sorted.map(i => i.code);
        groupedH('ch-' + id, labels, [
          { label: 'General upper secondary',    data: codes.map(c => val(mGen.get(c))), color: PALETTE[0] },
          { label: 'Vocational upper secondary', data: codes.map(c => val(mVoc.get(c))), color: PALETTE[1] },
        ], { unit: 'USD PPP', decimals: 0 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _postsec() {
      const id = 'c4-postsec';
      loader(id, true);
      try {
        const rows = await fetchData('exp_per_student', {
          EDUCATION_LEV: 'ISCED11_4',
          EXP_SOURCE: '_T',
          EXP_DESTINATION: 'INST_EDU',
          EXPENDITURE_TYPE: 'DIR_EXP',
          PRICE_BASE: 'V',
          UNIT_MEASURE: 'USD_PPP_ST',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r), year: r.TIME_PERIOD }));
        barH('ch-' + id, items, { unit: 'USD PPP', decimals: 0 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _fund() {
      const id = 'c4-fund';
      loader(id, true);
      try {
        // ISCED11_3_4 = upper secondary and post-secondary non-tertiary (all programmes)
        const base = {
          EDUCATION_LEV: 'ISCED11_3_4',
          EXP_DESTINATION: 'INST_EDU',
          UNIT_MEASURE: 'PT_EXP',
          PRICE_BASE: '_Z',
          Q_SHEET: '_Z',
        };
        const [rGov, rPri, rInt] = await Promise.all([
          fetchData('fund_source', { ...base, EXP_SOURCE: 'S13' },         { start: '2015' }),
          fetchData('fund_source', { ...base, EXP_SOURCE: 'S1D_NON_EDU' }, { start: '2015' }),
          fetchData('fund_source', { ...base, EXP_SOURCE: 'S2' },          { start: '2015' }),
        ]);
        const mGov = latestByArea(rGov);
        const mPri = latestByArea(rPri);
        const mInt = latestByArea(rInt);
        const allCodes = [...new Set([...mGov.keys(), ...mPri.keys(), ...mInt.keys()])];
        const sorted = sortItems(allCodes.map(code => ({ code, value: val(mGov.get(code)) })));
        const labels = sorted.map(i => areaLabel(i.code));
        const codes  = sorted.map(i => i.code);
        stackedH('ch-' + id, labels, [
          { label: 'Government',    data: codes.map(c => val(mGov.get(c))), color: PALETTE[0] },
          { label: 'Private',       data: codes.map(c => val(mPri.get(c))), color: PALETTE[1] },
          { label: 'International', data: codes.map(c => val(mInt.get(c))), color: PALETTE[3] },
        ], { unit: '%', max: 100 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── C5: Financing Tertiary Education ──────────────────────────────────────

  C5: {
    title: 'Financing Tertiary Education',
    subtitle: 'Tertiary education carries the highest per-student cost and the greatest reliance on private funding. ' +
      'Compare spending per student, its weight relative to national income, ' +
      'the public and private funding mix, and long-run spending trends across countries.',
    render() {
      return `
      <div class="panel-grid">
        ${panel({
          id: 'c5-usd', kicker: 'Spending per Student',
          title: 'Annual expenditure per student in tertiary education',
          note: 'USD PPP, all educational institutions (includes research expenditure)',
          source: SRC + ' — exp_per_student',
        })}
        ${panel({
          id: 'c5-gdpcap', kicker: 'Relative to Income',
          title: 'Tertiary spending per student as % of GDP per capita',
          note: '% of GDP per capita, all educational institutions',
          source: SRC + ' — exp_per_student',
        })}
      </div>
      ${panel({
        id: 'c5-fund', kicker: 'Funding Sources',
        title: 'Government and private funding of tertiary education',
        note: '% of expenditure — government, private, and international sources',
        source: SRC + ' — fund_source',
      })}
      ${panel({
        id: 'c5-trend', kicker: 'Trend',
        title: 'Tertiary education spending as % of GDP over time',
        note: '% of GDP, tertiary education, all sources',
        source: SRC + ' — exp_gdp',
      })}`;
    },
    async load() {
      await Promise.allSettled([this._usd(), this._gdpcap(), this._fund(), this._trend()]);
    },
    async _usd() {
      const id = 'c5-usd';
      loader(id, true);
      try {
        const rows = await fetchData('exp_per_student', {
          EDUCATION_LEV: 'ISCED11_5T8',
          EXP_SOURCE: '_T',
          EXP_DESTINATION: 'INST_EDU',
          EXPENDITURE_TYPE: 'DIR_EXP',
          PRICE_BASE: 'V',
          UNIT_MEASURE: 'USD_PPP_ST',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r), year: r.TIME_PERIOD }));
        barH('ch-' + id, items, { unit: 'USD PPP', decimals: 0 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _gdpcap() {
      const id = 'c5-gdpcap';
      loader(id, true);
      try {
        const rows = await fetchData('exp_per_student', {
          EDUCATION_LEV: 'ISCED11_5T8',
          EXP_SOURCE: '_T',
          EXP_DESTINATION: 'INST_EDU',
          EXPENDITURE_TYPE: 'DIR_EXP',
          PRICE_BASE: '_Z',
          UNIT_MEASURE: 'PT_B1GQ_POP',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r), year: r.TIME_PERIOD }));
        barH('ch-' + id, items, { unit: '%', decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _fund() {
      const id = 'c5-fund';
      loader(id, true);
      try {
        const base = {
          EDUCATION_LEV: 'ISCED11_5T8',
          EXP_DESTINATION: 'INST_EDU',
          UNIT_MEASURE: 'PT_EXP',
          PRICE_BASE: '_Z',
          Q_SHEET: '_Z',
        };
        const [rGov, rPri, rInt] = await Promise.all([
          fetchData('fund_source', { ...base, EXP_SOURCE: 'S13' },         { start: '2015' }),
          fetchData('fund_source', { ...base, EXP_SOURCE: 'S1D_NON_EDU' }, { start: '2015' }),
          fetchData('fund_source', { ...base, EXP_SOURCE: 'S2' },          { start: '2015' }),
        ]);
        const mGov = latestByArea(rGov);
        const mPri = latestByArea(rPri);
        const mInt = latestByArea(rInt);
        const allCodes = [...new Set([...mGov.keys(), ...mPri.keys(), ...mInt.keys()])];
        const sorted = sortItems(allCodes.map(code => ({ code, value: val(mGov.get(code)) })));
        const labels = sorted.map(i => areaLabel(i.code));
        const codes  = sorted.map(i => i.code);
        stackedH('ch-' + id, labels, [
          { label: 'Government',    data: codes.map(c => val(mGov.get(c))), color: PALETTE[0] },
          { label: 'Private',       data: codes.map(c => val(mPri.get(c))), color: PALETTE[1] },
          { label: 'International', data: codes.map(c => val(mInt.get(c))), color: PALETTE[3] },
        ], { unit: '%', max: 100 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _trend() {
      const id = 'c5-trend';
      loader(id, true);
      try {
        const areas = [...new Set([state.country, state.country2, 'OECD'].filter(Boolean))];
        const rows = await fetchData('exp_gdp', {
          REF_AREA: areas,
          EDUCATION_LEV: 'ISCED11_5T8',
          EXP_SOURCE: '_T',
          EXP_DESTINATION: 'INST_EDU',
        }, { start: '2000' });
        const mine = byYear(rows, state.country);
        const oecd = byYear(rows, 'OECD');
        const cmp  = state.country2 && state.country2 !== state.country ? byYear(rows, state.country2) : null;
        const years = [...new Set([...mine.years, ...oecd.years, ...(cmp ? cmp.years : [])])].sort();
        const pick = s => years.map(y => {
          const i = s.years.indexOf(y);
          return i < 0 ? null : s.values[i];
        });
        line('ch-' + id, years, [
          { label: areaLabel(state.country), data: pick(mine), color: '#E87722' },
          ...(cmp && cmp.years.length ? [{ label: areaLabel(state.country2), data: pick(cmp), color: '#00877A' }] : []),
          { label: 'OECD average',           data: pick(oecd), color: '#003865' },
        ], { unit: '%' });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

};
