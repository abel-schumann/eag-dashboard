// Chapter A — Educational Outcomes of Adults
import { fetchData, flowMeta, val, latestByArea, byYear } from '../sdmx.js';
import { barH, groupedH, stackedH, line, areaLabel, sortItems, PALETTE } from '../charts.js';
import { state, panel, loader, error, pbtnGroup, param } from '../ui.js';

const SRC = 'OECD Education at a Glance, OECD Data Explorer (live SDMX query)';

// Broad ISCED fields to show in A5 (broad level codes, non-aggregate).
// These are the standard broad ISCED-F 2013 fields available in attainment_field / emp_rate_field / earn_field / unemp_field.
const BROAD_FIELDS = ['F01', 'F02', 'F03', 'F04', 'F05', 'F06', 'F07', 'F08', 'F09', 'F10'];

// Trim verbose suffixes from field labels for display
function trimFieldLabel(label) {
  return (label || '')
    .replace(/\s*\(broad field level\)/gi, '')
    .replace(/\s*\(narrow field level\)/gi, '')
    .trim();
}

// Shared helper: build a field-by-field latest-per-area map for country vs OECD panels.
// Optional cmpCode collects a third series (compare country) into entry.cmp.
function buildFieldMap(rows, countryCode, cmpCode) {
  const byField = new Map();
  for (const r of rows) {
    if (val(r) === null) continue;
    const field = r.EDUCATION_FIELD;
    if (!BROAD_FIELDS.includes(field)) continue;
    if (!byField.has(field)) {
      byField.set(field, { country: null, oecd: null, cmp: null, label: r.EDUCATION_FIELD_LABEL || field });
    }
    const entry = byField.get(field);
    if (r.REF_AREA === countryCode) {
      if (!entry.country || r.TIME_PERIOD > entry.country.TIME_PERIOD) entry.country = r;
    } else if (r.REF_AREA === 'OECD') {
      if (!entry.oecd || r.TIME_PERIOD > entry.oecd.TIME_PERIOD) entry.oecd = r;
    } else if (cmpCode && r.REF_AREA === cmpCode) {
      if (!entry.cmp || r.TIME_PERIOD > entry.cmp.TIME_PERIOD) entry.cmp = r;
    }
  }
  return byField;
}

// ── A1: Educational Attainment ───────────────────────────────────────────────

export const pages = {

  A1: {
    title: 'Educational Attainment',
    subtitle: 'How educated are adults across OECD countries? ' +
      'Explore the share of people with below upper secondary, upper secondary, ' +
      'and tertiary qualifications — and how fast the tertiary share is growing.',
    render() {
      return `
      ${panel({
        id: 'a1-stack', kicker: 'Attainment',
        title: 'Educational attainment distribution by country',
        note: '% of population — below upper secondary / upper secondary / tertiary',
        source: SRC + ' — attainment',
        controls:
          pbtnGroup('a1-age',
            [['Y25T64', '25–64 years'], ['Y25T34', '25–34 years']],
            'Y25T64') +
          pbtnGroup('a1-sex',
            [['_T', 'Total'], ['F', 'Women'], ['M', 'Men']],
            '_T'),
      })}
      <div class="panel-grid">
        ${panel({
          id: 'a1-gender', kicker: 'Gender gap',
          title: 'Tertiary attainment by gender (25–34)',
          note: '% of 25–34 year-olds with tertiary qualification, women vs men',
          source: SRC + ' — attainment',
        })}
        ${panel({
          id: 'a1-trend', kicker: 'Trend',
          title: 'Tertiary attainment over time (25–34)',
          note: '%, highlight country vs OECD and EU averages, from 2000',
          source: SRC + ' — attainment',
        })}
      </div>`;
    },
    async load() {
      await Promise.allSettled([this._stack(), this._gender(), this._trend()]);
    },
    async _stack() {
      const id = 'a1-stack';
      loader(id, true);
      try {
        // attainment: AGE (5 codes) — age toggle; SEX (3) — sex toggle; ATTAINMENT_LEV (30) — fetch 3 bands.
        const age = param('a1-age', 'Y25T64');
        const sex = param('a1-sex', '_T');
        const [rLow, rMid, rTert] = await Promise.all([
          fetchData('attainment', { SEX: sex, AGE: age, ATTAINMENT_LEV: 'ISCED11A_0T2' }, { start: '2015' }),
          fetchData('attainment', { SEX: sex, AGE: age, ATTAINMENT_LEV: 'ISCED11A_3_4' }, { start: '2015' }),
          fetchData('attainment', { SEX: sex, AGE: age, ATTAINMENT_LEV: 'ISCED11A_5T8' }, { start: '2015' }),
        ]);
        const mLow  = latestByArea(rLow);
        const mMid  = latestByArea(rMid);
        const mTert = latestByArea(rTert);

        // Sort by tertiary share desc; pin averages first via sortItems
        const allCodes = [...new Set([...mTert.keys(), ...mMid.keys(), ...mLow.keys()])];
        const sorted = sortItems(allCodes.map(code => ({ code, value: val(mTert.get(code)) })));
        const labels = sorted.map(i => areaLabel(i.code));
        const codes  = sorted.map(i => i.code);

        stackedH('ch-' + id, labels, [
          { label: 'Below upper secondary', data: codes.map(c => val(mLow.get(c))),  color: PALETTE[3] },
          { label: 'Upper secondary',       data: codes.map(c => val(mMid.get(c))),  color: PALETTE[2] },
          { label: 'Tertiary',              data: codes.map(c => val(mTert.get(c))), color: PALETTE[0] },
        ], { unit: '%', max: 100 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _gender() {
      const id = 'a1-gender';
      loader(id, true);
      try {
        // attainment: SEX (3) — fetch F and M; AGE — pin Y25T34; ATTAINMENT_LEV — pin ISCED11A_5T8
        const [rF, rM] = await Promise.all([
          fetchData('attainment', { SEX: 'F', AGE: 'Y25T34', ATTAINMENT_LEV: 'ISCED11A_5T8' }, { start: '2015' }),
          fetchData('attainment', { SEX: 'M', AGE: 'Y25T34', ATTAINMENT_LEV: 'ISCED11A_5T8' }, { start: '2015' }),
        ]);
        const mF = latestByArea(rF);
        const mM = latestByArea(rM);

        const allCodes = [...new Set([...mF.keys(), ...mM.keys()])];
        const sorted = sortItems(allCodes.map(code => ({ code, value: val(mF.get(code)) })));
        const labels = sorted.map(i => areaLabel(i.code));
        const codes  = sorted.map(i => i.code);

        groupedH('ch-' + id, labels, [
          { label: 'Women', data: codes.map(c => val(mF.get(c))), color: PALETTE[4] },
          { label: 'Men',   data: codes.map(c => val(mM.get(c))), color: PALETTE[0] },
        ], { unit: '%', max: 100 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _trend() {
      const id = 'a1-trend';
      loader(id, true);
      try {
        // attainment: restrict REF_AREA to series; EU25 is in the flow's areas list.
        const rows = await fetchData('attainment', {
          REF_AREA: [...new Set([state.country, state.country2, 'OECD', 'EU25'].filter(Boolean))],
          SEX: '_T', AGE: 'Y25T34', ATTAINMENT_LEV: 'ISCED11A_5T8',
        }, { start: '2000' });
        const mine = byYear(rows, state.country);
        const oecd = byYear(rows, 'OECD');
        const eu   = byYear(rows, 'EU25');
        const cmp  = state.country2 && state.country2 !== state.country ? byYear(rows, state.country2) : null;
        const years = [...new Set([...mine.years, ...oecd.years, ...eu.years, ...(cmp ? cmp.years : [])])].sort();
        const pick  = s => years.map(y => { const i = s.years.indexOf(y); return i < 0 ? null : s.values[i]; });
        line('ch-' + id, years, [
          { label: areaLabel(state.country), data: pick(mine), color: '#E87722' },
          ...(cmp && cmp.years.length ? [{ label: areaLabel(state.country2), data: pick(cmp), color: '#00877A' }] : []),
          { label: 'OECD average',           data: pick(oecd), color: '#003865' },
          { label: 'EU average',             data: pick(eu),   color: '#9DC3E6' },
        ], { unit: '%' });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── A2: Transition to Work (NEET) ─────────────────────────────────────────

  A2: {
    title: 'Transition to Work (NEET)',
    subtitle: 'How many young adults are neither in education nor employment? ' +
      'See NEET rates by country, their composition (unemployed vs inactive), ' +
      'and how rates differ between young women and men.',
    render() {
      return `
      ${panel({
        id: 'a2-rate', kicker: 'NEET rate',
        title: 'NEET rate by country',
        note: '% of young adults not in employment, education or training — all attainment levels',
        source: SRC + ' — neet',
        controls: pbtnGroup('a2-age',
          [['Y18T24', '18–24'], ['Y15T19', '15–19'], ['Y20T24', '20–24'], ['Y15T29', '15–29']],
          'Y18T24'),
      })}
      <div class="panel-grid">
        ${panel({
          id: 'a2-comp', kicker: 'Composition',
          title: 'NEET composition: unemployed vs inactive (18–24)',
          note: '% of 18–24 year-olds — unemployed NEETs vs inactive NEETs',
          source: SRC + ' — neet',
        })}
        ${panel({
          id: 'a2-gender', kicker: 'Gender',
          title: 'NEET rate by gender (18–24)',
          note: '% of 18–24 year-olds not in employment, education or training',
          source: SRC + ' — neet',
        })}
      </div>`;
    },
    async load() {
      await Promise.allSettled([this._rate(), this._comp(), this._gender()]);
    },
    async _rate() {
      const id = 'a2-rate';
      loader(id, true);
      try {
        // neet: SEX (3) — pin _T; AGE (6) — toggle; ATTAINMENT_LEV (6) — pin _T;
        // EDU_STATUS (5) — pin NED; LABOUR_FORCE_STATUS (5) — pin NE.
        const age = param('a2-age', 'Y18T24');
        const rows = await fetchData('neet', {
          SEX: '_T', AGE: age, ATTAINMENT_LEV: '_T',
          EDU_STATUS: 'NED', LABOUR_FORCE_STATUS: 'NE',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r), year: r.TIME_PERIOD }));
        barH('ch-' + id, items, { unit: '%', max: 60 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _comp() {
      const id = 'a2-comp';
      loader(id, true);
      try {
        // NEET unemployed: EDU_STATUS=NED, LABOUR_FORCE_STATUS=UNE
        // NEET inactive:   EDU_STATUS=NED, LABOUR_FORCE_STATUS=OLF
        const [rUne, rOlf] = await Promise.all([
          fetchData('neet', { SEX: '_T', AGE: 'Y18T24', ATTAINMENT_LEV: '_T', EDU_STATUS: 'NED', LABOUR_FORCE_STATUS: 'UNE' }, { start: '2015' }),
          fetchData('neet', { SEX: '_T', AGE: 'Y18T24', ATTAINMENT_LEV: '_T', EDU_STATUS: 'NED', LABOUR_FORCE_STATUS: 'OLF' }, { start: '2015' }),
        ]);
        const mUne = latestByArea(rUne);
        const mOlf = latestByArea(rOlf);

        const allCodes = [...new Set([...mUne.keys(), ...mOlf.keys()])];
        // Sort by total NEET (unemployed + inactive) desc
        const sorted = sortItems(allCodes.map(code => ({
          code,
          value: (val(mUne.get(code)) ?? 0) + (val(mOlf.get(code)) ?? 0),
        })));
        const labels = sorted.map(i => areaLabel(i.code));
        const codes  = sorted.map(i => i.code);

        stackedH('ch-' + id, labels, [
          { label: 'Unemployed NEETs', data: codes.map(c => val(mUne.get(c))), color: PALETTE[1] },
          { label: 'Inactive NEETs',   data: codes.map(c => val(mOlf.get(c))), color: PALETTE[3] },
        ], { unit: '%' });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _gender() {
      const id = 'a2-gender';
      loader(id, true);
      try {
        const [rF, rM] = await Promise.all([
          fetchData('neet', { SEX: 'F', AGE: 'Y18T24', ATTAINMENT_LEV: '_T', EDU_STATUS: 'NED', LABOUR_FORCE_STATUS: 'NE' }, { start: '2015' }),
          fetchData('neet', { SEX: 'M', AGE: 'Y18T24', ATTAINMENT_LEV: '_T', EDU_STATUS: 'NED', LABOUR_FORCE_STATUS: 'NE' }, { start: '2015' }),
        ]);
        const mF = latestByArea(rF);
        const mM = latestByArea(rM);

        const allCodes = [...new Set([...mF.keys(), ...mM.keys()])];
        const sorted = sortItems(allCodes.map(code => ({ code, value: val(mF.get(code)) })));
        const labels = sorted.map(i => areaLabel(i.code));
        const codes  = sorted.map(i => i.code);

        groupedH('ch-' + id, labels, [
          { label: 'Young women', data: codes.map(c => val(mF.get(c))), color: PALETTE[4] },
          { label: 'Young men',   data: codes.map(c => val(mM.get(c))), color: PALETTE[0] },
        ], { unit: '%', max: 60 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── A3: Employment & Unemployment ─────────────────────────────────────────

  A3: {
    title: 'Labour Market Outcomes',
    subtitle: 'Does education pay off in the labour market? ' +
      'Compare employment, unemployment, participation and inactivity rates for adults ' +
      'at each level of qualification, and filter by gender.',
    render() {
      return `
      <div class="panel-grid">
        ${panel({
          id: 'a3-emp', kicker: 'Employment',
          title: 'Employment rate by attainment level',
          note: '% of adults (25–64) employed, by educational qualification',
          source: SRC + ' — emp_rate',
          controls: pbtnGroup('a3-sex',
            [['_T', 'Total'], ['F', 'Women'], ['M', 'Men']],
            '_T'),
        })}
        ${panel({
          id: 'a3-lm', kicker: 'Labour market',
          title: 'Labour market rates by attainment level',
          note: '% of adults (25–64), by educational qualification — sex filter applies',
          source: SRC + ' — unemp_rate / lf_rate / inactivity',
          controls: pbtnGroup('a3-measure',
            [['unemp_rate', 'Unemployment'], ['lf_rate', 'Participation'], ['inactivity', 'Inactivity']],
            'unemp_rate'),
        })}
      </div>
      ${panel({
        id: 'a3-duration', kicker: 'Long-term unemployment',
        title: 'Long-term unemployment: share unemployed for 12 months or more',
        note: '% of unemployed adults (25–64) unemployed for 12+ months — triennial data',
        source: SRC + ' — unemp_duration',
        controls: pbtnGroup('a3-dur-att',
          [['_T', 'All levels'], ['ISCED11A_0T2', 'Below upper secondary'], ['ISCED11A_3_4', 'Upper secondary'], ['ISCED11A_5T8', 'Tertiary']],
          '_T'),
      })}`;
    },
    async load() {
      await Promise.allSettled([this._emp(), this._lm(), this._duration()]);
    },
    async _emp() {
      const id = 'a3-emp';
      loader(id, true);
      try {
        // emp_rate: SEX (3) — toggle; AGE (5) — pin Y25T64; ATTAINMENT_LEV (30) — fetch 3 levels.
        const sex = param('a3-sex', '_T');
        const [rLow, rMid, rTert] = await Promise.all([
          fetchData('emp_rate', { SEX: sex, AGE: 'Y25T64', ATTAINMENT_LEV: 'ISCED11A_0T2' }, { start: '2015' }),
          fetchData('emp_rate', { SEX: sex, AGE: 'Y25T64', ATTAINMENT_LEV: 'ISCED11A_3_4' }, { start: '2015' }),
          fetchData('emp_rate', { SEX: sex, AGE: 'Y25T64', ATTAINMENT_LEV: 'ISCED11A_5T8' }, { start: '2015' }),
        ]);
        const mLow  = latestByArea(rLow);
        const mMid  = latestByArea(rMid);
        const mTert = latestByArea(rTert);

        const allCodes = [...new Set([...mTert.keys(), ...mMid.keys(), ...mLow.keys()])];
        const sorted = sortItems(allCodes.map(code => ({ code, value: val(mTert.get(code)) })));
        const labels = sorted.map(i => areaLabel(i.code));
        const codes  = sorted.map(i => i.code);

        groupedH('ch-' + id, labels, [
          { label: 'Below upper secondary', data: codes.map(c => val(mLow.get(c))),  color: PALETTE[3] },
          { label: 'Upper secondary',       data: codes.map(c => val(mMid.get(c))),  color: PALETTE[2] },
          { label: 'Tertiary',              data: codes.map(c => val(mTert.get(c))), color: PALETTE[0] },
        ], { unit: '%', max: 100 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _lm() {
      const id = 'a3-lm';
      loader(id, true);
      try {
        // measure switcher: unemp_rate / lf_rate / inactivity — all share the same dim layout.
        // Sex toggle (a3-sex) applies to this panel too.
        const sex     = param('a3-sex', '_T');
        const measure = param('a3-measure', 'unemp_rate');
        const [rLow, rMid, rTert] = await Promise.all([
          fetchData(measure, { SEX: sex, AGE: 'Y25T64', ATTAINMENT_LEV: 'ISCED11A_0T2' }, { start: '2015' }),
          fetchData(measure, { SEX: sex, AGE: 'Y25T64', ATTAINMENT_LEV: 'ISCED11A_3_4' }, { start: '2015' }),
          fetchData(measure, { SEX: sex, AGE: 'Y25T64', ATTAINMENT_LEV: 'ISCED11A_5T8' }, { start: '2015' }),
        ]);
        const mLow  = latestByArea(rLow);
        const mMid  = latestByArea(rMid);
        const mTert = latestByArea(rTert);

        const allCodes = [...new Set([...mLow.keys(), ...mMid.keys(), ...mTert.keys()])];
        // For lf_rate sort by tertiary desc (highest participation = best educated first);
        // for unemp/inactivity sort by below-upper-secondary desc (most impactful dim first).
        const sortSrc = measure === 'lf_rate'
          ? allCodes.map(code => ({ code, value: val(mTert.get(code)) }))
          : allCodes.map(code => ({ code, value: val(mLow.get(code)) }));
        const sorted = sortItems(sortSrc);
        const labels = sorted.map(i => areaLabel(i.code));
        const codes  = sorted.map(i => i.code);

        groupedH('ch-' + id, labels, [
          { label: 'Below upper secondary', data: codes.map(c => val(mLow.get(c))),  color: PALETTE[3] },
          { label: 'Upper secondary',       data: codes.map(c => val(mMid.get(c))),  color: PALETTE[2] },
          { label: 'Tertiary',              data: codes.map(c => val(mTert.get(c))), color: PALETTE[0] },
        ], { unit: '%' });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _duration() {
      const id = 'a3-duration';
      loader(id, true);
      try {
        // unemp_duration: MEASURE:POP, DURATION_UNEMP:M_GE12 (12+ months), UNIT_MEASURE:PT_UNEMPT_SUB (% of unemployed).
        // SEX: _T; AGE: Y25T64; ATTAINMENT_LEV: toggle (4 codes in this flow).
        // MEASURE and UNIT_MEASURE each have 2 codes — must pin both. Triennial data.
        const att = param('a3-dur-att', '_T');
        const rows = await fetchData('unemp_duration', {
          SEX: '_T', AGE: 'Y25T64', ATTAINMENT_LEV: att,
          MEASURE: 'POP',
          DURATION_UNEMP: 'M_GE12',
          UNIT_MEASURE: 'PT_UNEMPT_SUB',
        }, { start: '2010' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r), year: r.TIME_PERIOD }));
        barH('ch-' + id, items, { unit: '% of unemployed', decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── A4: Earnings Advantage ────────────────────────────────────────────────

  A4: {
    title: 'Earnings Advantage',
    subtitle: 'How much more do educated workers earn? ' +
      'See relative earnings by qualification level (upper secondary = 100), ' +
      'and how earners distribute across income bands by attainment level.',
    render() {
      return `
      <div class="panel-grid">
        ${panel({
          id: 'a4-rel', kicker: 'Relative earnings',
          title: 'Earnings relative to upper secondary workers',
          note: 'Index: upper secondary = 100, all workers 25–64, total hours arrangement',
          source: SRC + ' — earn_rel',
        })}
        ${panel({
          id: 'a4-distr', kicker: 'Earnings distribution',
          title: 'Share of workers above 150% of median earnings',
          note: '% of employed adults 25–64 earning more than 150% of the national median',
          source: SRC + ' — earn_distr',
          controls: pbtnGroup('a4-distr-att',
            [['ISCED11A_0T2', 'Below upper secondary'], ['ISCED11A_3_4', 'Upper secondary'], ['ISCED11A_5T8', 'Tertiary']],
            'ISCED11A_5T8'),
        })}
      </div>`;
    },
    async load() {
      await Promise.allSettled([this._rel(), this._distr()]);
    },
    async _rel() {
      const id = 'a4-rel';
      loader(id, true);
      try {
        // earn_rel: SEX (3) — pin _T; AGE (5) — pin Y25T64; ATTAINMENT_LEV (11) — fetch 2 key groups;
        // WORK_TIME_ARNGMNT (3) — pin _T (total).
        const [rLow, rTert] = await Promise.all([
          fetchData('earn_rel', { SEX: '_T', AGE: 'Y25T64', ATTAINMENT_LEV: 'ISCED11A_0T2', WORK_TIME_ARNGMNT: '_T' }, { start: '2015' }),
          fetchData('earn_rel', { SEX: '_T', AGE: 'Y25T64', ATTAINMENT_LEV: 'ISCED11A_5T8', WORK_TIME_ARNGMNT: '_T' }, { start: '2015' }),
        ]);
        const mLow  = latestByArea(rLow);
        const mTert = latestByArea(rTert);

        const allCodes = [...new Set([...mTert.keys(), ...mLow.keys()])];
        const sorted = sortItems(allCodes.map(code => ({ code, value: val(mTert.get(code)) })));
        const labels = sorted.map(i => areaLabel(i.code));
        const codes  = sorted.map(i => i.code);

        groupedH('ch-' + id, labels, [
          { label: 'Below upper secondary', data: codes.map(c => val(mLow.get(c))),  color: PALETTE[3] },
          { label: 'Tertiary',              data: codes.map(c => val(mTert.get(c))), color: PALETTE[0] },
        ], { unit: '(index, upper sec.=100)', decimals: 0 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _distr() {
      const id = 'a4-distr';
      loader(id, true);
      try {
        // earn_distr: SEX (3) — pin _T; AGE (4, no Y25T34) — pin Y25T64;
        // ATTAINMENT_LEV (12) — toggle; INCOME (7) — pin MIGT_150_LE200 + MIGT_200 for >150%.
        const att = param('a4-distr-att', 'ISCED11A_5T8');
        const [rBand1, rBand2] = await Promise.all([
          fetchData('earn_distr', { SEX: '_T', AGE: 'Y25T64', ATTAINMENT_LEV: att, INCOME: 'MIGT_150_LE200' }, { start: '2015' }),
          fetchData('earn_distr', { SEX: '_T', AGE: 'Y25T64', ATTAINMENT_LEV: att, INCOME: 'MIGT_200' }, { start: '2015' }),
        ]);
        const m1 = latestByArea(rBand1);
        const m2 = latestByArea(rBand2);

        // Combine both bands into a single "above 150% of median" share
        const allCodes = [...new Set([...m1.keys(), ...m2.keys()])];
        const items = allCodes.map(code => ({
          code,
          value: (val(m1.get(code)) ?? 0) + (val(m2.get(code)) ?? 0),
        })).filter(i => i.value > 0);
        barH('ch-' + id, items, { unit: '%', decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── A5: Outcomes by Field of Study ────────────────────────────────────────

  A5: {
    title: 'Outcomes by Field of Study',
    subtitle: 'Which fields of study lead to the best job prospects and earnings? ' +
      'Compare employment rates, unemployment rates, and relative earnings across disciplines ' +
      'for tertiary graduates in the highlight country and OECD average.',
    render() {
      return `
      ${panel({
        id: 'a5-emp', kicker: 'Employment by field',
        title: 'Employment rate of tertiary graduates by field of study',
        note: '% employed (25–64, all tertiary), highlight country and OECD average',
        source: SRC + ' — emp_rate_field',
      })}
      <div class="panel-grid">
        ${panel({
          id: 'a5-unemp', kicker: 'Unemployment by field',
          title: 'Unemployment rate of tertiary graduates by field of study',
          note: '% unemployed (25–64, all tertiary), highlight country and OECD average — triennial data',
          source: SRC + ' — unemp_field',
        })}
        ${panel({
          id: 'a5-field-att', kicker: 'Field distribution',
          title: 'What tertiary-educated adults studied',
          note: '% of tertiary-educated adults (25–64) by field of study, highlight country and OECD — triennial data',
          source: SRC + ' — attainment_field',
        })}
      </div>
      ${panel({
        id: 'a5-earn', kicker: 'Earnings by field',
        title: 'Relative earnings by field of study (highlight country)',
        note: 'Index vs all tertiary workers = 100, workers 25–64',
        source: SRC + ' — earn_field',
      })}`;
    },
    async load() {
      await Promise.allSettled([this._emp(), this._earn(), this._unempField(), this._attField()]);
    },
    async _emp() {
      const id = 'a5-emp';
      loader(id, true);
      try {
        // emp_rate_field: SEX (3) — pin _T; AGE (5) — pin Y25T64;
        // ATTAINMENT_LEV (4) — pin ISCED11A_5T8; EDUCATION_FIELD (22) — fetch broad fields.
        const cmpCode = state.country2 && state.country2 !== state.country ? state.country2 : null;
        const areas = [...new Set([state.country, state.country2, 'OECD'].filter(Boolean))].filter(c => flowMeta('emp_rate_field').areas.includes(c));
        const rows = await fetchData('emp_rate_field', {
          REF_AREA: areas,
          SEX: '_T', AGE: 'Y25T64', ATTAINMENT_LEV: 'ISCED11A_5T8',
          EDUCATION_FIELD: BROAD_FIELDS,
        }, { start: '2010' });

        const byField = buildFieldMap(rows, state.country, cmpCode);
        const items = [...byField.entries()]
          .map(([field, e]) => ({
            code: field,
            label: trimFieldLabel(e.label),
            value: val(e.country),
            oecd: val(e.oecd),
            cmp: val(e.cmp),
          }))
          .filter(i => i.value != null)
          .sort((a, b) => b.value - a.value);

        if (!items.length) {
          error(id, 'No field-level data for ' + areaLabel(state.country));
          return;
        }

        const hasCmp = cmpCode && items.some(i => i.cmp != null);
        groupedH('ch-' + id, items.map(i => i.label), [
          { label: areaLabel(state.country), data: items.map(i => i.value), color: '#E87722' },
          ...(hasCmp ? [{ label: areaLabel(state.country2), data: items.map(i => i.cmp), color: '#00877A' }] : []),
          { label: 'OECD average',           data: items.map(i => i.oecd),  color: '#003865' },
        ], { unit: '%', max: 100, decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _earn() {
      const id = 'a5-earn';
      loader(id, true);
      try {
        // earn_field: SEX (3) — pin _T; AGE (3) — pin Y25T64;
        // ATTAINMENT_LEV (4) — pin ISCED11A_5T8; EDUCATION_FIELD (22) — broad fields;
        // WORK_TIME_ARNGMNT (3) — pin _T; unit is PT_EARN_WR_ISCED11A_5T8 (vs all tertiary).
        const targetArea = flowMeta('earn_field').areas.includes(state.country) ? state.country : 'OECD';

        const rows = await fetchData('earn_field', {
          REF_AREA: targetArea,
          SEX: '_T', AGE: 'Y25T64', ATTAINMENT_LEV: 'ISCED11A_5T8',
          EDUCATION_FIELD: BROAD_FIELDS,
          WORK_TIME_ARNGMNT: '_T',
        }, { start: '2010' });

        // One row per field (latest), one area
        const byField = new Map();
        for (const r of rows) {
          if (val(r) === null) continue;
          const field = r.EDUCATION_FIELD;
          if (!BROAD_FIELDS.includes(field)) continue;
          const prev = byField.get(field);
          if (!prev || r.TIME_PERIOD > prev.TIME_PERIOD) byField.set(field, r);
        }

        const items = [...byField.entries()]
          .map(([field, r]) => ({
            code: field,
            label: trimFieldLabel(r.EDUCATION_FIELD_LABEL || field),
            value: val(r),
          }))
          .filter(i => i.value != null)
          .sort((a, b) => b.value - a.value);

        if (!items.length) {
          error(id, 'No earnings-by-field data for ' + areaLabel(targetArea));
          return;
        }

        barH('ch-' + id, items, { unit: '(index, all tertiary=100)', decimals: 0 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _unempField() {
      const id = 'a5-unemp';
      loader(id, true);
      try {
        // unemp_field: SEX (3) — pin _T; AGE (5) — pin Y25T64;
        // ATTAINMENT_LEV (4) — pin ISCED11A_5T8; EDUCATION_FIELD (22) — fetch broad fields.
        // Triennial flow.
        const cmpCode = state.country2 && state.country2 !== state.country ? state.country2 : null;
        const areas = [...new Set([state.country, state.country2, 'OECD'].filter(Boolean))].filter(c => flowMeta('unemp_field').areas.includes(c));
        const rows = await fetchData('unemp_field', {
          REF_AREA: areas,
          SEX: '_T', AGE: 'Y25T64', ATTAINMENT_LEV: 'ISCED11A_5T8',
          EDUCATION_FIELD: BROAD_FIELDS,
        }, { start: '2010' });

        const byField = buildFieldMap(rows, state.country, cmpCode);
        const items = [...byField.entries()]
          .map(([field, e]) => ({
            code: field,
            label: trimFieldLabel(e.label),
            value: val(e.country),
            oecd: val(e.oecd),
            cmp: val(e.cmp),
          }))
          .filter(i => i.value != null)
          .sort((a, b) => b.value - a.value);

        if (!items.length) {
          error(id, 'No unemployment-by-field data for ' + areaLabel(state.country));
          return;
        }

        const hasCmp = cmpCode && items.some(i => i.cmp != null);
        groupedH('ch-' + id, items.map(i => i.label), [
          { label: areaLabel(state.country), data: items.map(i => i.value), color: '#E87722' },
          ...(hasCmp ? [{ label: areaLabel(state.country2), data: items.map(i => i.cmp), color: '#00877A' }] : []),
          { label: 'OECD average',           data: items.map(i => i.oecd),  color: '#003865' },
        ], { unit: '%', decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _attField() {
      const id = 'a5-field-att';
      loader(id, true);
      try {
        // attainment_field: SEX (3) — pin _T; AGE (5) — pin Y25T64;
        // ATTAINMENT_LEV (4) — pin ISCED11A_5T8; EDUCATION_FIELD (22) — fetch broad fields.
        // Triennial flow; unit: % of population in same subgroup.
        const cmpCode = state.country2 && state.country2 !== state.country ? state.country2 : null;
        const areas = [...new Set([state.country, state.country2, 'OECD'].filter(Boolean))].filter(c => flowMeta('attainment_field').areas.includes(c));
        const rows = await fetchData('attainment_field', {
          REF_AREA: areas,
          SEX: '_T', AGE: 'Y25T64', ATTAINMENT_LEV: 'ISCED11A_5T8',
          EDUCATION_FIELD: BROAD_FIELDS,
        }, { start: '2010' });

        const byField = buildFieldMap(rows, state.country, cmpCode);
        const items = [...byField.entries()]
          .map(([field, e]) => ({
            code: field,
            label: trimFieldLabel(e.label),
            value: val(e.country),
            oecd: val(e.oecd),
            cmp: val(e.cmp),
          }))
          .filter(i => i.value != null)
          .sort((a, b) => b.value - a.value);

        if (!items.length) {
          error(id, 'No field distribution data for ' + areaLabel(state.country));
          return;
        }

        const hasCmp = cmpCode && items.some(i => i.cmp != null);
        groupedH('ch-' + id, items.map(i => i.label), [
          { label: areaLabel(state.country), data: items.map(i => i.value), color: '#E87722' },
          ...(hasCmp ? [{ label: areaLabel(state.country2), data: items.map(i => i.cmp), color: '#00877A' }] : []),
          { label: 'OECD average',           data: items.map(i => i.oecd),  color: '#003865' },
        ], { unit: '%', decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

  // ── A6: Equity in Outcomes ────────────────────────────────────────────────

  A6: {
    title: 'Equity in Outcomes',
    subtitle: 'How equal are educational outcomes and labour market outcomes across groups? ' +
      'Explore attainment and NEET gaps between native- and foreign-born adults, ' +
      'their earnings differences, and the gender pay gap by qualification level.',
    render() {
      return `
      ${panel({
        id: 'a6-migr', kicker: 'Migration gap',
        title: 'Tertiary attainment: native- vs foreign-born',
        note: '% with tertiary education, by country of birth — triennial data',
        source: SRC + ' — attainment_migr',
        controls: pbtnGroup('a6-migr-age',
          [['Y25T64', '25–64 years'], ['Y25T34', '25–34 years']],
          'Y25T64'),
      })}
      <div class="panel-grid">
        ${panel({
          id: 'a6-neet-migr', kicker: 'NEET by birth',
          title: 'NEET rate: native- vs foreign-born (18–24)',
          note: '% of 18–24 year-olds not in employment or education, by country of birth — triennial data',
          source: SRC + ' — neet_migr',
        })}
        ${panel({
          id: 'a6-earn-native', kicker: 'Earnings gap by birth',
          title: 'Foreign-born earnings relative to native-born',
          note: '% of native-born earnings, all qualifications combined, adults 25–64 — triennial data',
          source: SRC + ' — earn_native',
        })}
      </div>
      <div class="panel-grid">
        ${panel({
          id: 'a6-egap', kicker: 'Gender pay gap',
          title: 'Women\'s earnings as % of men\'s, by attainment level',
          note: "Women's earnings as % of men's (all working hours), adults 25–64",
          source: SRC + ' — earn_gender',
          controls: pbtnGroup('a6-egap-filter',
            [
              ['_T',              'All levels'],
              ['ISCED11A_0T2',    'Below upper secondary'],
              ['ISCED11A_3_4',    'Upper secondary'],
              ['ISCED11A_5T8',    'Tertiary'],
            ],
            '_T'),
        })}
        ${panel({
          id: 'a6-egap-att', kicker: 'Pay gap by level',
          title: 'Gender pay gap across attainment levels',
          note: "Women's earnings as % of men's, by qualification level — highlight country vs OECD",
          source: SRC + ' — earn_gender',
        })}
      </div>`;
    },
    async load() {
      await Promise.allSettled([
        this._migr(), this._neetMigr(), this._earnNative(),
        this._egap(), this._egapAtt(),
      ]);
    },
    async _migr() {
      const id = 'a6-migr';
      loader(id, true);
      try {
        // attainment_migr: SEX (3) — pin _T; AGE (5) — toggle Y25T64/Y25T34;
        // ATTAINMENT_LEV (4) — pin ISCED11A_5T8; BIRTH_PLACE (4) — fetch NB and FB;
        // MIGRATION_AGE (4) — pin _T (total, all migration ages) for FB, _Z for NB.
        const age = param('a6-migr-age', 'Y25T64');
        const [rNB, rFB] = await Promise.all([
          // Native-born have no migration age, so their data sits under MIGRATION_AGE=_Z, not _T.
          fetchData('attainment_migr', { SEX: '_T', AGE: age, ATTAINMENT_LEV: 'ISCED11A_5T8', BIRTH_PLACE: 'NB', MIGRATION_AGE: '_Z' }, { start: '2010' }),
          fetchData('attainment_migr', { SEX: '_T', AGE: age, ATTAINMENT_LEV: 'ISCED11A_5T8', BIRTH_PLACE: 'FB', MIGRATION_AGE: '_T' }, { start: '2010' }),
        ]);
        const mNB = latestByArea(rNB);
        const mFB = latestByArea(rFB);

        const allCodes = [...new Set([...mNB.keys(), ...mFB.keys()])];
        const sorted = sortItems(allCodes.map(code => ({ code, value: val(mNB.get(code)) })));
        const labels = sorted.map(i => areaLabel(i.code));
        const codes  = sorted.map(i => i.code);

        groupedH('ch-' + id, labels, [
          { label: 'Native-born',  data: codes.map(c => val(mNB.get(c))), color: PALETTE[0] },
          { label: 'Foreign-born', data: codes.map(c => val(mFB.get(c))), color: PALETTE[2] },
        ], { unit: '%', max: 100 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _neetMigr() {
      const id = 'a6-neet-migr';
      loader(id, true);
      try {
        // neet_migr: BIRTH_PLACE:NB uses MIGRATION_AGE:_Z (not applicable for native-born),
        // BIRTH_PLACE:FB uses MIGRATION_AGE:_T (all migration ages) — same pattern as attainment_migr.
        // EDU_STATUS:NED + LABOUR_FORCE_STATUS:NE = not in education and not employed.
        // AGE has only Y15T29 and Y18T24; pin Y18T24. SEX:_T. Triennial.
        const [rNB, rFB] = await Promise.all([
          fetchData('neet_migr', {
            SEX: '_T', AGE: 'Y18T24',
            BIRTH_PLACE: 'NB', MIGRATION_AGE: '_Z',
            EDU_STATUS: 'NED', LABOUR_FORCE_STATUS: 'NE',
          }, { start: '2010' }),
          fetchData('neet_migr', {
            SEX: '_T', AGE: 'Y18T24',
            BIRTH_PLACE: 'FB', MIGRATION_AGE: '_T',
            EDU_STATUS: 'NED', LABOUR_FORCE_STATUS: 'NE',
          }, { start: '2010' }),
        ]);
        const mNB = latestByArea(rNB);
        const mFB = latestByArea(rFB);

        const allCodes = [...new Set([...mNB.keys(), ...mFB.keys()])];
        // Sort by foreign-born NEET desc — highlights countries with large disparities first
        const sorted = sortItems(allCodes.map(code => ({ code, value: val(mFB.get(code)) })));
        const labels = sorted.map(i => areaLabel(i.code));
        const codes  = sorted.map(i => i.code);

        groupedH('ch-' + id, labels, [
          { label: 'Native-born',  data: codes.map(c => val(mNB.get(c))), color: PALETTE[0] },
          { label: 'Foreign-born', data: codes.map(c => val(mFB.get(c))), color: PALETTE[2] },
        ], { unit: '%' });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _earnNative() {
      const id = 'a6-earn-native';
      loader(id, true);
      try {
        // earn_native: BIRTH_PLACE:FB (only FB available for relative earnings vs native-born),
        // MIGRATION_AGE:_T (total, all migration ages), ATTAINMENT_LEV:_T (all levels combined),
        // AGE:Y25T64, SEX:_T, WORK_TIME_ARNGMNT:_T (all hours arrangements).
        // Unit: PT_EARN_WR_NB (% of native-born earnings). Triennial.
        const rows = await fetchData('earn_native', {
          SEX: '_T', AGE: 'Y25T64', ATTAINMENT_LEV: '_T',
          BIRTH_PLACE: 'FB', MIGRATION_AGE: '_T',
          WORK_TIME_ARNGMNT: '_T',
        }, { start: '2010' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r), year: r.TIME_PERIOD }));
        barH('ch-' + id, items, { unit: '% of native-born earnings', decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _egap() {
      const id = 'a6-egap';
      loader(id, true);
      try {
        // earn_gender: SEX is pinned to F (single code); AGE (5) — pin Y25T64;
        // ATTAINMENT_LEV (12) — toggle; WORK_TIME_ARNGMNT (3) — pin _T.
        const att = param('a6-egap-filter', '_T');
        const rows = await fetchData('earn_gender', {
          AGE: 'Y25T64', ATTAINMENT_LEV: att, WORK_TIME_ARNGMNT: '_T',
        }, { start: '2015' });
        const latest = latestByArea(rows);
        const items = [...latest.entries()].map(([code, r]) => ({ code, value: val(r), year: r.TIME_PERIOD }));
        barH('ch-' + id, items, { unit: '% of men\'s earnings', decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
    async _egapAtt() {
      const id = 'a6-egap-att';
      loader(id, true);
      try {
        // Fetch four attainment levels for highlight country + OECD to compare gap across levels.
        // earn_gender: SEX pinned F; AGE — pin Y25T64; ATTAINMENT_LEV — fetch 3 meaningful levels + total.
        const ATT_LEVELS = [
          { code: 'ISCED11A_0T2', label: 'Below upper sec.' },
          { code: 'ISCED11A_3_4', label: 'Upper secondary' },
          { code: 'ISCED11A_5T8', label: 'Tertiary' },
        ];
        const cmpCode = state.country2 && state.country2 !== state.country ? state.country2 : null;
        const areas = [...new Set([state.country, state.country2, 'OECD'].filter(Boolean))];

        const fetches = ATT_LEVELS.map(lev =>
          fetchData('earn_gender', {
            REF_AREA: areas,
            AGE: 'Y25T64', ATTAINMENT_LEV: lev.code, WORK_TIME_ARNGMNT: '_T',
          }, { start: '2015' })
        );
        const results = await Promise.all(fetches);
        const maps = results.map(rows => latestByArea(rows));

        const labels = ATT_LEVELS.map(l => l.label);

        const countryData = maps.map(m => val(m.get(state.country)));
        const oecdData    = maps.map(m => val(m.get('OECD')));
        const cmpData     = cmpCode ? maps.map(m => val(m.get(cmpCode))) : null;

        // Only draw if we have some data
        if (countryData.every(v => v == null) && oecdData.every(v => v == null)) {
          error(id, 'No gender earnings data available for ' + areaLabel(state.country));
          return;
        }

        const hasCmp = cmpData && cmpData.some(v => v != null);
        groupedH('ch-' + id, labels, [
          { label: areaLabel(state.country), data: countryData, color: '#E87722' },
          ...(hasCmp ? [{ label: areaLabel(state.country2), data: cmpData, color: '#00877A' }] : []),
          { label: 'OECD average',           data: oecdData,    color: '#003865' },
        ], { unit: '% of men\'s earnings', decimals: 1 });
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },

};
