// Chapter C — Education Funding and Expenditure
import { fetchData, val, latestByArea, byYear } from '../sdmx.js';
import { barH, groupedH, stackedH, line, fmt, areaLabel, sortItems, PALETTE } from '../charts.js';
import { state, panel, loader, error, pbtnGroup, param } from '../ui.js';

const SRC = 'OECD Education at a Glance, OECD Data Explorer (live SDMX query)';

// ── C1: Spending per Student ──────────────────────────────────────────────────

export const pages = {

  C1: {
    title: 'Spending per Student',
    subtitle: 'How much does each country invest in education per student? ' +
      'Compare absolute spending and spending as a share of GDP per capita, ' +
      'from primary through tertiary education.',
    render() {
      return `
      <div class="panel-grid">
        ${panel({
          id: 'c1-usd', kicker: 'Spending',
          title: 'Annual expenditure per student by country',
          note: 'USD PPP, all educational institutions',
          source: SRC + ' — exp_per_student',
          controls: pbtnGroup('c1-usd-lev',
            [['ISCED11_0', 'Early childhood'], ['ISCED11_1', 'Primary'], ['ISCED11_2_3', 'Secondary'], ['ISCED11_5T8', 'Tertiary']],
            'ISCED11_1'),
        })}
        ${panel({
          id: 'c1-gdp', kicker: 'Spending vs. GDP/capita',
          title: 'Expenditure per student as % of GDP per capita',
          note: '% of GDP per capita, same education levels',
          source: SRC + ' — exp_per_student',
          controls: pbtnGroup('c1-gdp-lev',
            [['ISCED11_0', 'Early childhood'], ['ISCED11_1', 'Primary'], ['ISCED11_2_3', 'Secondary'], ['ISCED11_5T8', 'Tertiary']],
            'ISCED11_1'),
        })}
      </div>`;
    },
    async load() {
      await Promise.allSettled([this._usd(), this._gdp()]);
    },
    async _usd() {
      const id = 'c1-usd';
      loader(id, true);
      try {
        const lev = param('c1-usd-lev', 'ISCED11_1');
        const rows = await fetchData('exp_per_student', {
          EDUCATION_LEV: lev,
          EXP_SOURCE: '_T',
          EXP_DESTINATION: 'INST_EDU',
          EXPENDITURE_TYPE: 'DIR_EXP',
          PRICE_BASE: 'V',
          UNIT_MEASURE: 'USD_PPP_ST',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r) }));
        barH('ch-' + id, items, { unit: 'USD PPP', decimals: 0 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _gdp() {
      const id = 'c1-gdp';
      loader(id, true);
      try {
        const lev = param('c1-gdp-lev', 'ISCED11_1');
        const rows = await fetchData('exp_per_student', {
          EDUCATION_LEV: lev,
          EXP_SOURCE: '_T',
          EXP_DESTINATION: 'INST_EDU',
          EXPENDITURE_TYPE: 'DIR_EXP',
          PRICE_BASE: '_Z',
          UNIT_MEASURE: 'PT_B1GQ_POP',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r) }));
        barH('ch-' + id, items, { unit: '%', decimals: 1, max: 100 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── C2: Spending as a Share of GDP ────────────────────────────────────────

  C2: {
    title: 'Spending as a Share of GDP',
    subtitle: 'What proportion of national wealth does each country allocate to education? ' +
      'Compare spending across education levels and track trends over time.',
    render() {
      return `
      ${panel({
        id: 'c2-gdp', kicker: 'Expenditure',
        title: 'Expenditure on education as % of GDP',
        note: '% of GDP, all educational institutions',
        source: SRC + ' — exp_gdp',
        controls: pbtnGroup('c2-gdp-lev',
          [
            ['ISCED11_1T8', 'Primary to tertiary total'],
            ['ISCED11_1', 'Primary'],
            ['ISCED11_2_3', 'Secondary'],
            ['ISCED11_5T8', 'Tertiary'],
          ],
          'ISCED11_1T8') +
          pbtnGroup('c2-gdp-src',
          [['_T', 'All sources'], ['S13', 'Public only']],
          '_T'),
      })}
      ${panel({
        id: 'c2-trend', kicker: 'Trend',
        title: 'Spending trends: highlight country vs OECD average',
        note: '% of GDP, primary to tertiary, over time',
        source: SRC + ' — exp_gdp',
      })}`;
    },
    async load() {
      await Promise.allSettled([this._gdp(), this._trend()]);
    },
    async _gdp() {
      const id = 'c2-gdp';
      loader(id, true);
      try {
        const lev = param('c2-gdp-lev', 'ISCED11_1T8');
        const src = param('c2-gdp-src', '_T');
        const rows = await fetchData('exp_gdp', {
          EDUCATION_LEV: lev,
          EXP_SOURCE: src,
          EXP_DESTINATION: 'INST_EDU',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r) }));
        barH('ch-' + id, items, { unit: '%', decimals: 2, max: 10 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _trend() {
      const id = 'c2-trend';
      loader(id, true);
      try {
        const areas = [state.country, 'OECD'];
        const rows = await fetchData('exp_gdp', {
          REF_AREA: areas,
          EDUCATION_LEV: 'ISCED11_1T8',
          EXP_SOURCE: '_T',
          EXP_DESTINATION: 'INST_EDU',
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
          { label: 'OECD average', data: pick(oecd), color: '#003865' },
        ], { unit: '%' });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── C3: Public & Private Funding ──────────────────────────────────────────

  C3: {
    title: 'Public & Private Funding',
    subtitle: 'Who pays for education? ' +
      'Explore the balance between government, private, and international funding ' +
      'across education levels.',
    render() {
      return `
      <div class="panel-grid">
        ${panel({
          id: 'c3-prim', kicker: 'Primary to Tertiary',
          title: 'Funding sources by country',
          note: '% of expenditure — government, private, and international',
          source: SRC + ' — fund_source',
        })}
        ${panel({
          id: 'c3-tert', kicker: 'Tertiary Focus',
          title: 'Tertiary education funding sources',
          note: '% of expenditure — government, private, and international',
          source: SRC + ' — fund_source',
        })}
      </div>`;
    },
    async load() {
      await Promise.allSettled([this._prim(), this._tert()]);
    },
    async _prim() {
      const id = 'c3-prim';
      loader(id, true);
      try {
        const [rGov, rPri, rInt] = await Promise.all([
          fetchData('fund_source', {
            EDUCATION_LEV: 'ISCED11_1T8',
            EXP_SOURCE: 'S13',
            EXP_DESTINATION: 'INST_EDU',
            UNIT_MEASURE: 'PT_EXP',
            PRICE_BASE: '_Z',
          }, { start: '2015' }),
          fetchData('fund_source', {
            EDUCATION_LEV: 'ISCED11_1T8',
            EXP_SOURCE: 'S1D_NON_EDU',
            EXP_DESTINATION: 'INST_EDU',
            UNIT_MEASURE: 'PT_EXP',
            PRICE_BASE: '_Z',
          }, { start: '2015' }),
          fetchData('fund_source', {
            EDUCATION_LEV: 'ISCED11_1T8',
            EXP_SOURCE: 'S2',
            EXP_DESTINATION: 'INST_EDU',
            UNIT_MEASURE: 'PT_EXP',
            PRICE_BASE: '_Z',
          }, { start: '2015' }),
        ]);
        const mGov = latestByArea(rGov);
        const mPri = latestByArea(rPri);
        const mInt = latestByArea(rInt);

        const allCodes = [...new Set([...mGov.keys(), ...mPri.keys(), ...mInt.keys()])];
        const sorted = sortItems(
          allCodes.map(code => ({ code, value: val(mGov.get(code)) }))
        );
        const labels = sorted.map(i => areaLabel(i.code));
        const codes = sorted.map(i => i.code);

        stackedH('ch-' + id, labels, [
          { label: 'Government', data: codes.map(c => val(mGov.get(c))), color: PALETTE[0] },
          { label: 'Private', data: codes.map(c => val(mPri.get(c))), color: PALETTE[1] },
          { label: 'International', data: codes.map(c => val(mInt.get(c))), color: PALETTE[3] },
        ], { unit: '%', max: 100 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _tert() {
      const id = 'c3-tert';
      loader(id, true);
      try {
        const [rGov, rPri, rInt] = await Promise.all([
          fetchData('fund_source', {
            EDUCATION_LEV: 'ISCED11_5T8',
            EXP_SOURCE: 'S13',
            EXP_DESTINATION: 'INST_EDU',
            UNIT_MEASURE: 'PT_EXP',
            PRICE_BASE: '_Z',
          }, { start: '2015' }),
          fetchData('fund_source', {
            EDUCATION_LEV: 'ISCED11_5T8',
            EXP_SOURCE: 'S1D_NON_EDU',
            EXP_DESTINATION: 'INST_EDU',
            UNIT_MEASURE: 'PT_EXP',
            PRICE_BASE: '_Z',
          }, { start: '2015' }),
          fetchData('fund_source', {
            EDUCATION_LEV: 'ISCED11_5T8',
            EXP_SOURCE: 'S2',
            EXP_DESTINATION: 'INST_EDU',
            UNIT_MEASURE: 'PT_EXP',
            PRICE_BASE: '_Z',
          }, { start: '2015' }),
        ]);
        const mGov = latestByArea(rGov);
        const mPri = latestByArea(rPri);
        const mInt = latestByArea(rInt);

        const allCodes = [...new Set([...mGov.keys(), ...mPri.keys(), ...mInt.keys()])];
        const sorted = sortItems(
          allCodes.map(code => ({ code, value: val(mGov.get(code)) }))
        );
        const labels = sorted.map(i => areaLabel(i.code));
        const codes = sorted.map(i => i.code);

        stackedH('ch-' + id, labels, [
          { label: 'Government', data: codes.map(c => val(mGov.get(c))), color: PALETTE[0] },
          { label: 'Private', data: codes.map(c => val(mPri.get(c))), color: PALETTE[1] },
          { label: 'International', data: codes.map(c => val(mInt.get(c))), color: PALETTE[3] },
        ], { unit: '%', max: 100 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── C4: Education in Government Budgets ───────────────────────────────────

  C4: {
    title: 'Education in Government Budgets',
    subtitle: 'How prominent is education in government spending? ' +
      'See education’s share of total government expenditure ' +
      'and how it has evolved over time.',
    render() {
      return `
      ${panel({
        id: 'c4-share', kicker: 'Budget Share',
        title: 'Education as % of total government expenditure',
        note: '% of general government expenditure',
        source: SRC + ' — gov_exp_share',
      })}
      ${panel({
        id: 'c4-trend', kicker: 'Trend',
        title: 'Government education spending over time',
        note: '% of total government expenditure — highlight country vs OECD',
        source: SRC + ' — gov_exp_share',
      })}`;
    },
    async load() {
      await Promise.allSettled([this._share(), this._trend()]);
    },
    async _share() {
      const id = 'c4-share';
      loader(id, true);
      try {
        // EDUCATION_LEV has 22 codes — pin to primary-to-tertiary total or rows multiply per area.
        const rows = await fetchData('gov_exp_share', { EDUCATION_LEV: 'ISCED11_1T8' }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r) }));
        barH('ch-' + id, items, { unit: '%', decimals: 2, max: 15 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _trend() {
      const id = 'c4-trend';
      loader(id, true);
      try {
        const areas = [state.country, 'OECD'];
        const rows = await fetchData('gov_exp_share', {
          REF_AREA: areas,
          EDUCATION_LEV: 'ISCED11_1T8',   // else 22 levels × years → saw-tooth line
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
          { label: 'OECD average', data: pick(oecd), color: '#003865' },
        ], { unit: '%' });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── C5: What the Money Buys ──────────────────────────────────────────────

  C5: {
    title: 'What the Money Buys',
    subtitle: 'How is education spending allocated? ' +
      'Explore staff compensation costs and the split between ' +
      'current operations and capital investment.',
    render() {
      return `
      <div class="panel-grid">
        ${panel({
          id: 'c5-staff', kicker: 'Staff Costs',
          title: 'Staff compensation as share of expenditure',
          note: '% of total expenditure, all education levels',
          source: SRC + ' — exp_staff',
        })}
        ${panel({
          id: 'c5-curcap', kicker: 'Current vs Capital',
          title: 'Current and capital expenditure by country',
          note: '% of total expenditure, all education levels',
          source: SRC + ' — exp_cur_cap',
        })}
      </div>`;
    },
    async load() {
      await Promise.allSettled([this._staff(), this._curcap()]);
    },
    async _staff() {
      const id = 'c5-staff';
      loader(id, true);
      try {
        // These flows only report monetary amounts (USD_PPP), not shares, so we
        // compute staff compensation as a % of total current expenditure ourselves.
        const base = { EDUCATION_LEV: 'ISCED11_1T8', EXP_SOURCE: '_T', EXP_DESTINATION: 'INST_EDU',
                       PRICE_BASE: 'V', UNIT_MEASURE: 'USD_PPP' };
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
      const id = 'c5-curcap';
      loader(id, true);
      try {
        // Compute current vs capital as a 100%-stacked split from USD_PPP amounts.
        const base = { EDUCATION_LEV: 'ISCED11_1T8', EXP_SOURCE: '_T', EXP_DESTINATION: 'INST_EDU',
                       PRICE_BASE: 'V', UNIT_MEASURE: 'USD_PPP' };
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

};
