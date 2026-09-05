// Overview: hero stats + featured charts. Reference implementation for page modules.
import { fetchData, val, latestByArea, byYear } from '../sdmx.js';
import { barH, line, fmt, areaLabel } from '../charts.js';
import { state, panel, loader, error } from '../ui.js';

const SRC = 'OECD Education at a Glance, OECD Data Explorer (live SDMX query)';

function statCardHtml(id, kicker, sub, color, page) {
  return `<div class="stat-card stat-link" style="--ch-color:${color}" onclick="_goPage('${page}')" title="Open the full indicator page">
    <div class="stat-kicker">${kicker}</div>
    <div class="stat-val" id="${id}">—</div>
    <div class="stat-sub">${sub}</div>
  </div>`;
}

export const pages = {
  overview: {
    title: 'Education at a Glance',
    subtitle: 'Interactive companion to the OECD’s annual compendium of education statistics. ' +
      'All figures are fetched live from the OECD Data Explorer. Pick a highlight country above; ' +
      'browse indicators by chapter in the sidebar.',
    render() {
      return `
      <div class="qchips">
        <span class="qc-lead">I want to know…</span>
        ${[
          ['How educated are adults?', 'A1'],
          ['Do graduates earn more?', 'A4'],
          ['How many young people are NEET?', 'A2'],
          ['What does a student cost?', 'C1'],
          ['Who pays for education?', 'C3'],
          ['How much do teachers earn?', 'D3'],
          ['How big are classes?', 'D1'],
          ['What do students study?', 'B4'],
          ['How international are universities?', 'B5'],
          ['How long is the school year?', 'D6'],
        ].map(([q, pg]) => `<button class="qchip" onclick="_goPage('${pg}')">${q}</button>`).join('')}
      </div>
      <div class="stat-row">
        ${statCardHtml('st-tert', 'Tertiary attainment', 'of 25-34 year-olds, highlight country', '#0070CC', 'A1')}
        ${statCardHtml('st-neet', 'NEET rate', '18-24 year-olds not in employment, education or training', '#00877A', 'A2')}
        ${statCardHtml('st-exp', 'Spending per student', 'USD PPP, primary to tertiary', '#C8A227', 'C1')}
        ${statCardHtml('st-sal', 'Teacher salary', 'actual, lower secondary, USD PPP', '#8C6BB1', 'D3')}
      </div>
      <div class="panel-grid">
        ${panel({ id: 'ov-tert', kicker: 'Outcomes', title: 'Tertiary attainment of young adults',
          note: '25-34 year-olds with a tertiary qualification, %', source: SRC })}
        ${panel({ id: 'ov-exp', kicker: 'Finance', title: 'Annual expenditure per student',
          note: 'USD PPP, primary to tertiary, all services', source: SRC })}
      </div>
      ${panel({ id: 'ov-trend', kicker: 'Trend', title: 'Tertiary attainment over time',
        note: '25-34 year-olds, % — highlight country vs OECD and EU averages', source: SRC })}`;
    },
    async load() {
      await Promise.allSettled([this._tert(), this._exp(), this._trend()]);
    },
    async _tert() {
      loader('ov-tert', true);
      try {
        const rows = await fetchData('attainment',
          { SEX: '_T', AGE: 'Y25T34', ATTAINMENT_LEV: 'ISCED11A_5T8' }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r), year: r.TIME_PERIOD }));
        barH('ch-ov-tert', items, { unit: '%', max: 100 });
        const mine = latest.get(state.country);
        document.getElementById('st-tert').textContent = mine ? fmt(val(mine), 1) + ' %' : '—';
        loader('ov-tert', false);
      } catch (e) { error('ov-tert', e.message); }
    },
    async _exp() {
      loader('ov-exp', true);
      try {
        const rows = await fetchData('exp_per_student', {
          EDUCATION_LEV: 'ISCED11_1T8', EXP_SOURCE: '_T', EXP_DESTINATION: 'INST_EDU',
          EXPENDITURE_TYPE: 'DIR_EXP', PRICE_BASE: 'V', UNIT_MEASURE: 'USD_PPP_ST',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r), year: r.TIME_PERIOD }));
        barH('ch-ov-exp', items, { unit: 'USD', decimals: 0 });
        const mine = latest.get(state.country);
        document.getElementById('st-exp').textContent = mine ? fmt(val(mine), 0) : '—';
        loader('ov-exp', false);
      } catch (e) { error('ov-exp', e.message); }
      this._neetStat(); this._salStat();
    },
    async _trend() {
      loader('ov-trend', true);
      try {
        const rows = await fetchData('attainment', {
          REF_AREA: [...new Set([state.country, state.country2, 'OECD', 'EU25'].filter(Boolean))],
          SEX: '_T', AGE: 'Y25T34', ATTAINMENT_LEV: 'ISCED11A_5T8',
        }, { start: '2000' });
        const mine = byYear(rows, state.country);
        const oecd = byYear(rows, 'OECD');
        const eu   = byYear(rows, 'EU25');
        const cmp  = state.country2 && state.country2 !== state.country ? byYear(rows, state.country2) : null;
        const years = [...new Set([...mine.years, ...oecd.years, ...eu.years, ...(cmp ? cmp.years : [])])].sort();
        const pick = s => years.map(y => { const i = s.years.indexOf(y); return i < 0 ? null : s.values[i]; });
        line('ch-ov-trend', years, [
          { label: areaLabel(state.country), data: pick(mine), color: '#E87722' },
          ...(cmp && cmp.years.length ? [{ label: areaLabel(state.country2), data: pick(cmp), color: '#00877A' }] : []),
          { label: 'OECD average', data: pick(oecd), color: '#003865' },
          { label: 'EU average', data: pick(eu), color: '#9DC3E6' },
        ], { unit: '%' });
        loader('ov-trend', false);
      } catch (e) { error('ov-trend', e.message); }
    },
    async _neetStat() {
      try {
        const rows = await fetchData('neet', {
          REF_AREA: state.country, SEX: '_T', AGE: 'Y18T24', ATTAINMENT_LEV: '_T',
          EDU_STATUS: 'NED', LABOUR_FORCE_STATUS: 'NE',
        }, { start: '2015' });
        const latest = latestByArea(rows).get(state.country);
        document.getElementById('st-neet').textContent = latest ? fmt(val(latest), 1) + ' %' : '—';
      } catch { /* stat stays em-dash */ }
    },
    async _salStat() {
      try {
        const rows = await fetchData('sal_actual', {
          REF_AREA: state.country, UNIT_MEASURE: 'USD_PPP',
          EDUCATION_LEV: 'ISCED11_24', AGE: 'Y25T64', SEX: '_T',
        }, { start: '2015' });
        const latest = latestByArea(rows).get(state.country);
        document.getElementById('st-sal').textContent = latest ? fmt(val(latest), 0) : '—';
      } catch { /* stat stays em-dash */ }
    },
  },
};
