// Country Profile — an automated "country note": headline indicators with rank,
// OECD comparison, sparklines, generated narrative, and closest-system matches.
import { fetchData, val, latestByArea, byYear } from '../sdmx.js';
import { areaLabel, AVG_CODES } from '../charts.js';
import { state, loader, error } from '../ui.js';

const SRC = 'OECD Education at a Glance, OECD Data Explorer (live SDMX query)';

// Headline indicators. One query each (all countries, from 2005) feeds the latest
// value, the OECD comparison, the rank distribution and the sparkline.
// dir: 'high' = higher is better, 'low' = lower is better, 'neutral' = no value judgement.
const INDICATORS = [
  {
    id: 'tert', label: 'Tertiary attainment, 25–34',
    unit: '%', dec: 1, dir: 'high', page: 'A1',
    flow: 'attainment',
    filters: { SEX: '_T', AGE: 'Y25T34', ATTAINMENT_LEV: 'ISCED11A_5T8' },
    sentence: (v, c) => `${v} of young adults in ${c} hold a tertiary qualification`,
  },
  {
    id: 'neet', label: 'NEET rate, 18–24',
    unit: '%', dec: 1, dir: 'low', page: 'A2',
    flow: 'neet',
    filters: { SEX: '_T', AGE: 'Y18T24', ATTAINMENT_LEV: '_T', EDU_STATUS: 'NED', LABOUR_FORCE_STATUS: 'NE' },
    sentence: (v, c) => `${v} of 18–24 year-olds are not in employment, education or training`,
  },
  {
    id: 'emp', label: 'Employment rate, tertiary-educated',
    unit: '%', dec: 1, dir: 'high', page: 'A3',
    flow: 'emp_rate',
    filters: { SEX: '_T', AGE: 'Y25T64', ATTAINMENT_LEV: 'ISCED11A_5T8' },
    sentence: (v, c) => `${v} of tertiary-educated adults are employed`,
  },
  {
    id: 'premium', label: 'Earnings premium, tertiary',
    unit: '', dec: 0, dir: 'high', page: 'A4', noteUnit: 'index, upper secondary = 100',
    flow: 'earn_rel',
    filters: { SEX: '_T', AGE: 'Y25T64', ATTAINMENT_LEV: 'ISCED11A_5T8', WORK_TIME_ARNGMNT: '_T' },
    sentence: (v, c) => `tertiary graduates earn ${v} for every 100 earned by upper-secondary workers`,
  },
  {
    id: 'spend', label: 'Spending per student',
    unit: 'USD', dec: 0, dir: 'neutral', page: 'C1', noteUnit: 'USD PPP, primary to tertiary',
    flow: 'exp_per_student',
    filters: { EDUCATION_LEV: 'ISCED11_1T8', EXP_SOURCE: '_T', EXP_DESTINATION: 'INST_EDU',
               EXPENDITURE_TYPE: 'DIR_EXP', PRICE_BASE: 'V', UNIT_MEASURE: 'USD_PPP_ST' },
    sentence: (v, c) => `${c} spends ${v} per student per year (USD, purchasing-power adjusted)`,
  },
  {
    id: 'gdp', label: 'Education spending, share of GDP',
    unit: '%', dec: 2, dir: 'neutral', page: 'C2',
    flow: 'exp_gdp',
    filters: { EDUCATION_LEV: 'ISCED11_1T8', EXP_SOURCE: '_T', EXP_DESTINATION: 'INST_EDU' },
    sentence: (v, c) => `${v} of GDP goes to primary-to-tertiary education`,
  },
  {
    id: 'pub', label: 'Government share of funding',
    unit: '%', dec: 1, dir: 'neutral', page: 'C3',
    flow: 'fund_source',
    filters: { EDUCATION_LEV: 'ISCED11_1T8', EXP_SOURCE: 'S13', EXP_DESTINATION: 'INST_EDU',
               UNIT_MEASURE: 'PT_EXP', PRICE_BASE: '_Z' },
    sentence: (v, c) => `${v} of education funding comes from government`,
  },
  {
    id: 'sal', label: 'Teacher salary (actual, lower secondary)',
    unit: 'USD', dec: 0, dir: 'high', page: 'D3', noteUnit: 'USD PPP, age 25–64, public institutions',
    flow: 'sal_actual',
    filters: { UNIT_MEASURE: 'USD_PPP', EDUCATION_LEV: 'ISCED11_24', AGE: 'Y25T64', SEX: '_T' },
    sentence: (v, c) => `lower-secondary teachers earn ${v} per year (USD, purchasing-power adjusted)`,
  },
  {
    id: 'salrel', label: 'Teacher pay vs other graduates',
    unit: '', dec: 2, dir: 'high', page: 'D3', noteUnit: 'ratio vs tertiary-educated workers, 15 yrs exp.',
    flow: 'sal_sta_rel',
    filters: { MEASURE: 'SAL_STA_REL_TER', UNIT_MEASURE: 'FCTR_EARN_FT_TER',
               EDUCATION_LEV: 'ISCED11_24', PERS_QUAL_LEV: 'TYP_EXP', PERS_EXP_LEV: 'EXP15' },
    sentence: (v, c) => `teachers earn ${v}× what other tertiary-educated workers earn`,
  },
  {
    id: 'ratio', label: 'Students per teacher, primary',
    unit: '', dec: 1, dir: 'low', page: 'D1', noteUnit: 'students per teaching staff',
    flow: 'stu_teacher_ratio',
    filters: { EDUCATION_LEV: 'ISCED11_1', INST_TYPE_EDU: 'INST_EDU' },
    sentence: (v, c) => `primary schools have ${v} students per teacher`,
  },
  {
    id: 'mob', label: 'International students (bachelor’s)',
    unit: '%', dec: 1, dir: 'neutral', page: 'B5',
    flow: 'mobile_share',
    filters: { EDUCATION_LEV: 'ISCED11_6', MEASURE: 'ENRL', SEX: '_T' },
    sentence: (v, c) => `${v} of bachelor’s students come from abroad`,
  },
  {
    id: 'vet', label: 'VET share, upper secondary',
    unit: '%', dec: 1, dir: 'neutral', page: 'B2',
    noteUnit: '% of upper-secondary students in vocational programmes',
    // Derived: ENRL(vocational upper-sec) / ENRL(upper-sec), joined by area+year so
    // ranks and sparklines work (no ready-made within-level VET-share flow exists).
    async fetch() {
      const rows = await fetchData('enrol_counts', {
        EDUCATION_LEV: ['ISCED11_35', 'ISCED11_3'],
        MEASURE: 'ENRL',
        MOBILITY: '_T',
        SEX: '_T',
      }, { start: '2005' });
      const voc = new Map(), tot = new Map();
      for (const r of rows) {
        const v = val(r);
        if (v == null) continue;
        const key = r.REF_AREA + '|' + r.TIME_PERIOD;
        if (r.EDUCATION_LEV === 'ISCED11_35') voc.set(key, v);
        else if (r.EDUCATION_LEV === 'ISCED11_3') tot.set(key, v);
      }
      const out = [];
      for (const [key, nVoc] of voc) {
        const nTot = tot.get(key);
        if (nTot == null || nTot <= 0) continue;
        const [REF_AREA, TIME_PERIOD] = key.split('|');
        out.push({ REF_AREA, TIME_PERIOD, OBS_VALUE: nVoc / nTot * 100 });
      }
      return out;
    },
    sentence: (v, c) => `${v} of upper-secondary students are in vocational programmes`,
  },
];

const isCountry = c => /^[A-Z]{3}$/.test(c) && !AVG_CODES.includes(c);
const nf = (v, dec) => v == null ? '—'
  : Number(v).toLocaleString('en', { minimumFractionDigits: dec, maximumFractionDigits: dec });

const ord = n => {
  const s = ['th', 'st', 'nd', 'rd'], m = n % 100;
  return n + (s[(m - 20) % 10] || s[m] || s[0]);
};

// per-indicator stats computed from one query's rows
function analyse(rows, ind) {
  const latest = latestByArea(rows);
  const dist = [...latest.entries()].filter(([c]) => isCountry(c));
  const values = dist.map(([, r]) => val(r)).filter(v => v != null);
  const mean = values.length ? values.reduce((a, b) => a + b, 0) / values.length : null;
  const sd = values.length > 1
    ? Math.sqrt(values.reduce((a, b) => a + (b - mean) ** 2, 0) / (values.length - 1)) : null;
  const sortedVals = dist.map(([, r]) => val(r)).filter(x => x != null)
    .sort((a, b) => ind.dir === 'low' ? a - b : b - a);
  const rankOf = v => v == null ? null : sortedVals.findIndex(x => x === v) + 1;

  const mine = latest.get(state.country);
  const v = val(mine);
  const mine2 = state.country2 ? latest.get(state.country2) : null;
  const v2 = val(mine2);
  return {
    v, year: mine ? mine.TIME_PERIOD : null,
    v2, year2: mine2 ? mine2.TIME_PERIOD : null,
    oecd: val(latest.get('OECD')),
    n: values.length, rank: rankOf(v), rank2: rankOf(v2), mean, sd,
    z: (v != null && sd) ? (v - mean) / sd : null,
    zByCountry: new Map(dist.map(([c, r]) => [c, sd ? (val(r) - mean) / sd : null])),
    spark: byYear(rows.filter(r => r.REF_AREA === state.country), state.country),
    spark2: state.country2
      ? byYear(rows.filter(r => r.REF_AREA === state.country2), state.country2)
      : null,
  };
}

function sparkSvg(spark, spark2) {
  const vs = spark && spark.values;
  if (!vs || vs.length < 3) return '<span class="pf-nospark">—</span>';
  const vs2 = (spark2 && spark2.values && spark2.values.length >= 3) ? spark2.values : null;
  const all = vs2 ? [...vs, ...vs2] : vs;
  const min = Math.min(...all), max = Math.max(...all);
  const range = max - min || 1;
  const W = 110, H = 30;
  const line = (values, years) => values.map((v, i) =>
    `${(i / (values.length - 1)) * W},${H - 3 - ((v - min) / range) * (H - 6)}`).join(' ');
  const pts = line(vs, spark.years);
  const [lx, ly] = pts.split(' ').pop().split(',');
  const second = vs2
    ? `<polyline points="${line(vs2, spark2.years)}" fill="none" stroke="#00877A" stroke-width="1.5" opacity="0.85"/>`
    : '';
  return `<svg class="pf-spark" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">
    ${second}
    <polyline points="${pts}" fill="none" stroke="#E87722" stroke-width="1.5"/>
    <circle cx="${lx}" cy="${ly}" r="2.4" fill="#E87722"/>
  </svg>`;
}

function rankChip(rank, n, ind) {
  if (rank == null) return '';
  const word = ind.dir === 'low' ? 'lowest' : 'highest';
  const cls = rank <= Math.ceil(n / 4) ? 'top'
    : rank > n - Math.ceil(n / 4) ? 'bottom' : 'mid';
  return `<span class="pf-rank pf-rank-${cls}">${ord(rank)} ${word} of ${n}</span>`;
}

function card(ind, a) {
  const unit = ind.unit === 'USD' ? '' : ind.unit;
  const fmtVal = v => v == null ? '—'
    : (ind.unit === 'USD' ? nf(v, ind.dec) : nf(v, ind.dec) + (unit ? ' ' + unit : ''));

  // With a compare country: two labelled value rows with equal billing, both ranked.
  const valueBlock = state.country2
    ? `<div class="pf-duel">
        <div class="pf-duelrow pf-duel-a">
          <span class="pf-duelname">${areaLabel(state.country)}</span>
          <span class="pf-val pf-val-a">${fmtVal(a.v)}</span>
          ${rankChip(a.rank, a.n, ind)}
        </div>
        <div class="pf-duelrow pf-duel-b">
          <span class="pf-duelname">${areaLabel(state.country2)}</span>
          <span class="pf-val pf-val-b">${fmtVal(a.v2)}</span>
          ${rankChip(a.rank2, a.n, ind)}
        </div>
      </div>`
    : `<div class="pf-valrow">
        <span class="pf-val">${fmtVal(a.v)}</span>
        ${a.year ? `<span class="pf-year">${a.year}</span>` : ''}
      </div>`;

  return `<div class="pf-card" data-page="${ind.page}" onclick="_goPage('${ind.page}')" title="Open ${ind.page}">
    <div class="pf-label">${ind.label}</div>
    ${valueBlock}
    <div class="pf-comparow">
      ${a.oecd != null ? `<span class="pf-oecd">OECD ${nf(a.oecd, ind.dec)}</span>` : ''}
      ${state.country2 && a.year ? `<span class="pf-year">${a.year}</span>` : ''}
    </div>
    <div class="pf-bottomrow">
      ${state.country2 ? '' : rankChip(a.rank, a.n, ind)}
      ${sparkSvg(a.spark, a.spark2)}
    </div>
    ${ind.noteUnit ? `<div class="pf-unitnote">${ind.noteUnit}</div>` : ''}
  </div>`;
}

function standoutHtml(results) {
  const items = results
    .filter(({ a }) => a.z != null && a.n >= 15)
    .sort((x, y) => Math.abs(y.a.z) - Math.abs(x.a.z))
    .slice(0, 4);
  if (!items.length) return '<p class="pf-none">Not enough data to compute.</p>';
  const c = areaLabel(state.country);
  return '<ul class="pf-standout">' + items.map(({ ind, a }) => {
    const above = a.v > a.mean;
    const strength = Math.abs(a.z) > 1.6 ? 'far ' : Math.abs(a.z) > 0.9 ? 'well ' : 'somewhat ';
    const dirWord = above ? 'above' : 'below';
    const vTxt = ind.unit === 'USD' ? nf(a.v, ind.dec) + ' USD' : nf(a.v, ind.dec) + (ind.unit ? ' ' + ind.unit : '');
    return `<li onclick="_goPage('${ind.page}')">
      <strong>${ind.label}</strong> — ${ind.sentence(vTxt, c)},
      ${strength}${dirWord} the OECD average of ${nf(a.mean, ind.dec)}${ind.unit === '%' ? ' %' : ''}
      <span class="pf-golink">${ind.page} →</span></li>`;
  }).join('') + '</ul>';
}

function similarHtml(results) {
  // standardized distance over indicators both countries report
  const dists = [];
  const others = new Set();
  results.forEach(({ a }) => a.zByCountry.forEach((_, c) => { if (c !== state.country) others.add(c); }));
  for (const c of others) {
    let sum = 0, n = 0;
    for (const { a } of results) {
      const zMine = a.zByCountry.get(state.country);
      const zOther = a.zByCountry.get(c);
      if (zMine != null && zOther != null) { sum += (zMine - zOther) ** 2; n++; }
    }
    if (n >= 7) dists.push({ c, d: Math.sqrt(sum / n) });
  }
  if (dists.length < 3) return '<p class="pf-none">Not enough overlapping data.</p>';
  const top = dists.sort((x, y) => x.d - y.d).slice(0, 3);
  return `<p class="pf-similar">Across these headline indicators, the education systems most similar to
    <strong>${areaLabel(state.country)}</strong> are
    ${top.map(t => `<strong>${areaLabel(t.c)}</strong>`).join(', ').replace(/, ([^,]*)$/, ' and $1')}.</p>`;
}

export const pages = {
  profile: {
    title: 'Country Profile',
    subtitle: 'An automated country note: where the highlight country stands on the headline ' +
      'indicators of Education at a Glance — values, OECD comparison, rank and trend — ' +
      'with the most striking findings summarised in plain language.',
    render() {
      return `
      <div class="pf-head" id="pf-head"></div>
      <div class="panel pf-panel">
        <div class="panel-head"><div>
          <div class="panel-kicker">Headline indicators</div>
          <h3 class="panel-title" id="pf-title">Loading…</h3>
          <div class="panel-note">Click any card to open the full indicator page. Sparklines show the trend since 2005.</div>
        </div>
        <button class="pbtn pf-print" onclick="window.print()">Print country brief</button>
        </div>
        <div class="panel-body">
          <div class="pf-grid" id="pf-grid"></div>
          <div class="loading" id="ld-pf"><div class="spinner"></div>Assembling country profile…</div>
        </div>
        <div class="panel-src">Source: ${SRC}</div>
      </div>
      <div class="panel-grid">
        <div class="panel">
          <div class="panel-head"><div>
            <div class="panel-kicker">Narrative</div>
            <h3 class="panel-title">What stands out</h3>
            <div class="panel-note">The indicators where this country deviates most from the OECD average.</div>
          </div></div>
          <div class="panel-body" id="pf-standout"></div>
        </div>
        <div class="panel">
          <div class="panel-head"><div>
            <div class="panel-kicker">Peers</div>
            <h3 class="panel-title">Closest education systems</h3>
            <div class="panel-note">Nearest neighbours on the standardized headline-indicator profile.</div>
          </div></div>
          <div class="panel-body" id="pf-similar"></div>
        </div>
      </div>`;
    },
    async load() {
      const id = 'pf';
      loader(id, true);
      document.getElementById('pf-title').textContent =
        areaLabel(state.country) + (state.country2 ? ` — compared with ${areaLabel(state.country2)}` : '');
      // Compare banner: an active status when comparing, otherwise a visible prompt so the
      // "Compare with" control (top bar) is easy to discover from this page.
      const head = document.getElementById('pf-head');
      if (head) {
        head.className = 'pf-head pf-compare-banner' + (state.country2 ? ' is-on' : '');
        head.innerHTML = state.country2
          ? `<span class="pf-cmp-dot"></span>Comparing <strong>${areaLabel(state.country)}</strong>
             with <strong>${areaLabel(state.country2)}</strong> — every card shows both.
             <button class="pf-cmp-clear" onclick="_clearCompare()">Clear</button>`
          : `<span class="pf-cmp-dot"></span>Add a second country with
             <strong>“Compare with”</strong> in the bar above to see the two side by side on every indicator.`;
      }
      try {
        const settled = await Promise.allSettled(
          INDICATORS.map(ind => ind.fetch ? ind.fetch() : fetchData(ind.flow, ind.filters, { start: '2005' })));
        const results = [];
        settled.forEach((res, i) => {
          if (res.status === 'fulfilled' && res.value.length) {
            results.push({ ind: INDICATORS[i], a: analyse(res.value, INDICATORS[i]) });
          }
        });
        if (!results.length) { error(id, 'No data received — the OECD API may be rate-limiting; retry in a minute.'); return; }
        document.getElementById('pf-grid').innerHTML = results.map(({ ind, a }) => card(ind, a)).join('');
        document.getElementById('pf-standout').innerHTML = standoutHtml(results);
        document.getElementById('pf-similar').innerHTML = similarHtml(results);
        loader(id, false);
      } catch (e) { error(id, e.message); }
    },
  },
};
