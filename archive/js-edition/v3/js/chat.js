// Data Finder chat — helps users find any education dataset on the OECD Data Explorer
// (all OECD.EDU.IMEP = Education at a Glance + OECD.EDU.ECS = TALIS dataflows).
//
// Architecture (the anti-hallucination design):
//   DETERMINISTIC CORE — the only component allowed to touch data:
//     * every dataset/dimension/code the bot mentions comes verbatim from the machine-
//       readable SDMX catalog (v3/data/chat_catalog.json);
//     * every proposed query is validated against the catalog before the user sees it;
//     * data is fetched only after explicit user confirmation;
//     * the "What exactly am I seeing?" caption is generated from the query + the actual
//       response (never by the language model);
//     * zero-observation results are intercepted — instead of an empty chart the bot
//       probes which codes DO have data and offers them.
//   LANGUAGE LAYER:
//     * Claude with two tools — get_flow_details and propose_query — via an API key the
//       user pastes (stored only in this browser). The model can only SELECT catalog
//       items; everything it selects is re-validated here. It is instructed never to
//       state data values, and it never sees them (only coverage metadata).
//     * An API key is required. Haiku is the default model: this task is constrained
//       selection with a deterministic validator behind it, so the cheapest model is
//       usually sufficient — the dropdown offers stronger ones for tricky requests.
import { AREA_NAMES } from './catalog.js';

// ── constants ────────────────────────────────────────────────────
// Deployed: fetch OECD data via the same-origin /oecd proxy (functions/oecd/) —
// direct cross-origin fetches get bot-managed 429s with no CORS headers (see js/sdmx.js).
// Localhost has no functions runtime, so fall back to the direct API there.
const SDMX_BASE = ['localhost', '127.0.0.1', '[::1]'].includes(location.hostname)
  ? 'https://sdmx.oecd.org/public/rest' : '/oecd';
const ANTHROPIC_URL = 'https://api.anthropic.com/v1/messages';
const LS_KEY = 'eag_chat_api_key';
const LS_MODEL = 'eag_chat_model';
// cheapest first — selection-with-validation rarely needs a bigger model
const MODELS = [
  ['claude-haiku-4-5', 'Haiku 4.5 — cheapest, recommended'],
  ['claude-sonnet-4-6', 'Sonnet 4.6 — stronger, ~3× dearer'],
  ['claude-opus-4-8', 'Opus 4.8 — strongest, ~5× dearer'],
];
const DEFAULT_MODEL = MODELS[0][0];
const AVG_CODES = ['OECD', 'EU25', 'EU22', 'G20'];
const MAX_TOOL_ROUNDS = 8;

let CAT = null;            // chat catalog {flows: {id: {...}}, agencies, generated}
let catPromise = null;

// ── catalog ──────────────────────────────────────────────────────
function loadCatalog() {
  if (!catPromise) {
    // resolve relative to this module so the chat works from any page
    catPromise = fetch(new URL('../data/chat_catalog.json', import.meta.url))
      .then(r => { if (!r.ok) throw new Error('catalog HTTP ' + r.status); return r.json(); })
      .then(j => { CAT = j; return j; });
  }
  return catPromise;
}

const flowById = id => (CAT && CAT.flows[id]) || null;

// ── deterministic core: validation ───────────────────────────────
// A proposal = {flow_id, filters: {DIM: code|[codes]}, start_year?, end_year?, title?}
// Returns {ok, errors[], pinned:{dim:code[]}, freeDims[], shape}
export function validateProposal(p) {
  const errors = [];
  const flow = flowById(p.flow_id);
  if (!flow) return { ok: false, errors: [`Unknown dataset id "${p.flow_id}" — it is not in the catalogue.`] };

  const filters = p.filters || {};
  const pinned = {};
  for (const [dim, v] of Object.entries(filters)) {
    if (!flow.dims.includes(dim)) {
      errors.push(`"${dim}" is not a dimension of this dataset. Its dimensions are: ${flow.dims.join(', ')}.`);
      continue;
    }
    const valid = dim === 'REF_AREA' ? new Set(flow.areas) : new Set(Object.keys(flow.codes[dim] || {}));
    const codes = Array.isArray(v) ? v : [v];
    for (const c of codes) {
      if (!valid.has(c)) errors.push(`Code "${c}" does not exist in dimension ${dim} of this dataset.`);
    }
    // one code per non-country dimension — several would mix series in one chart and
    // make the generated "exactly what you see" description ambiguous
    if (dim !== 'REF_AREA' && codes.length > 1) {
      errors.push(`Pick exactly ONE code for ${dim} (got ${codes.length}). One chart shows one selection; offer the user separate fetches instead.`);
    }
    pinned[dim] = codes;
  }
  if (errors.length) return { ok: false, errors };

  // auto-pin the rest: single-code dims, then totals/OBS defaults
  const freeDims = [];
  for (const dim of flow.dims) {
    if (dim === 'REF_AREA' || pinned[dim]) continue;
    const codes = Object.keys(flow.codes[dim] || {});
    if (codes.length <= 1) { if (codes.length === 1) pinned[dim] = [codes[0]]; continue; }
    const dflt = ['OBS', '_T', '_TX_U', '_Z'].find(c => codes.includes(c));
    if (dim === 'STATISTICAL_OPERATION' && codes.includes('OBS')) pinned[dim] = ['OBS'];
    else if (dflt && dim !== 'MEASURE' && dim !== 'UNIT_MEASURE') pinned[dim] = [dflt];
    else freeDims.push(dim);
  }

  // displayable shapes: countries-bar, single-country time series, or one free dim
  const refPinned = pinned.REF_AREA && pinned.REF_AREA.length;
  const singleCountry = refPinned && pinned.REF_AREA.length === 1;
  let shape;
  if (freeDims.length === 0) shape = singleCountry ? 'timeseries' : 'countries';
  else if (freeDims.length === 1 && singleCountry) shape = 'bydim';
  else {
    return {
      ok: false, pinned, freeDims,
      errors: [`These dimensions still have several possible codes and must be pinned (or pick a single country to break the data down by one of them): ${freeDims.map(d => `${d} (${Object.keys(flow.codes[d]).length} codes)`).join('; ')}.`],
    };
  }
  return { ok: true, errors: [], pinned, freeDims, shape, flow };
}

// ── deterministic core: fetch + parse ────────────────────────────
function buildKey(flow, pinned) {
  return flow.dims.map(d => (pinned[d] || []).join('+')).join('.');
}

function queryUrl(flow, pinned, start, end) {
  return `${SDMX_BASE}/data/${flow.agency},${flow.id},${flow.version}/${buildKey(flow, pinned)}` +
    `?format=csvfilewithlabels&startPeriod=${start || 2000}&endPeriod=${end || 2030}`;
}

function parseCsv(txt) {
  if (!txt) return [];
  const lines = txt.replace(/\r/g, '').split('\n').filter(l => l.trim());
  if (lines.length < 2) return [];
  const split = s => {
    const out = []; let cur = '', q = false;
    for (const ch of s) {
      if (ch === '"') { q = !q; continue; }
      if (ch === ',' && !q) { out.push(cur); cur = ''; continue; }
      cur += ch;
    }
    out.push(cur); return out;
  };
  const head = split(lines[0]);
  const names = head.map((h, i) =>
    (i > 0 && /^[A-Z0-9_]+$/.test(head[i - 1]) && !/^[A-Z0-9_]+$/.test(h)) ? head[i - 1] + '_LABEL' : h);
  return lines.slice(1).map(l => {
    const vs = split(l), o = {};
    names.forEach((n, i) => { o[n] = vs[i] ?? ''; });
    return o;
  });
}

async function fetchRows(url) {
  const res = await fetch(url);
  if (res.status === 404) return [];
  if (!res.ok) throw new Error('OECD API error ' + res.status + (res.status === 429 ? ' (rate limited — wait a minute)' : ''));
  return parseCsv(await res.text()).filter(r => (r.OBS_VALUE || '').trim() !== '');
}

// ── deterministic core: coverage + caption (anti-hallucination) ──
function analyseRows(rows, shape, flow, pinned) {
  const countries = [...new Set(rows.map(r => r.REF_AREA))];
  const years = [...new Set(rows.map(r => r.TIME_PERIOD))].sort();
  const unit = rows[0] && (rows[0].UNIT_MEASURE_LABEL ||
    (flow.codes.UNIT_MEASURE || {})[(pinned.UNIT_MEASURE || [])[0]] || '');
  return { countries, years, unit, obs: rows.length };
}

// The caption is assembled ONLY from catalog labels, the executed query and the
// returned rows. The language model has no part in it.
function captionHtml(flow, pinned, cov, url, shape) {
  const dimLines = flow.dims
    .filter(d => d !== 'REF_AREA' && pinned[d] && pinned[d].length)
    .map(d => {
      const labels = pinned[d].map(c => `${(flow.codes[d] || {})[c] || c}`).join(' + ');
      return `<li><span class="dfc-dim">${d}</span> = ${esc(labels)}</li>`;
    }).join('');
  const areaLine = pinned.REF_AREA && pinned.REF_AREA.length
    ? `<li><span class="dfc-dim">Countries</span> = ${pinned.REF_AREA.map(c => esc(AREA_NAMES[c] || c)).join(', ')}</li>`
    : `<li><span class="dfc-dim">Countries</span> = all with data (${cov.countries.length} found)</li>`;
  const shown = shape === 'countries'
    ? 'latest available year per country'
    : shape === 'timeseries' ? 'all available years' : 'latest available year per category';
  return `<div class="dfc-caption">
    <div class="dfc-cap-title">What exactly am I seeing?</div>
    <ul>
      <li><span class="dfc-dim">Dataset</span> = “${esc(flow.name)}” (${esc(flow.agency)}, ${esc(flow.id)} v${esc(flow.version)})</li>
      ${areaLine}
      ${dimLines}
      <li><span class="dfc-dim">Unit</span> = ${esc(cov.unit || 'see dataset')}</li>
      <li><span class="dfc-dim">Shown</span> = ${shown}; data cover ${esc(cov.years[0] || '—')}–${esc(cov.years[cov.years.length - 1] || '—')}, ${cov.obs} observations, ${cov.countries.length} countr${cov.countries.length === 1 ? 'y' : 'ies'}</li>
      <li><span class="dfc-dim">Source</span> = fetched live from the OECD SDMX API · <a href="${url}" target="_blank" rel="noopener">raw query</a></li>
    </ul>
    <div class="dfc-cap-note">This description is generated automatically from the query and the returned data — not written by the assistant.</div>
  </div>`;
}

// ── deterministic core: display ──────────────────────────────────
let chartSeq = 0;

function displayResult(flow, pinned, rows, shape, url) {
  const cov = analyseRows(rows, shape, flow, pinned);
  const id = 'dfchart-' + (++chartSeq);
  const wrap = document.createElement('div');
  wrap.className = 'df-msg df-bot df-result';
  wrap.innerHTML = `<div class="df-chart-box"><canvas id="${id}"></canvas></div>
    ${captionHtml(flow, pinned, cov, url, shape)}
    <div class="df-result-tools">
      <button class="df-tool" data-act="csv">Download CSV</button>
      <button class="df-tool" data-act="table">Show table</button>
    </div>
    <div class="df-table-box" style="display:none"></div>`;
  logEl().appendChild(wrap);

  // shape the data
  let labels = [], values = [], seriesLabel = '';
  if (shape === 'countries') {
    const latest = new Map();
    for (const r of rows) {
      const prev = latest.get(r.REF_AREA);
      if (!prev || r.TIME_PERIOD > prev.TIME_PERIOD) latest.set(r.REF_AREA, r);
    }
    const items = [...latest.entries()]
      .map(([c, r]) => ({ c, v: parseFloat(r.OBS_VALUE) }))
      .filter(i => Number.isFinite(i.v))
      .sort((a, b) => (AVG_CODES.includes(a.c) ? 1 : 0) - (AVG_CODES.includes(b.c) ? 1 : 0) || b.v - a.v);
    const avgs = items.filter(i => AVG_CODES.includes(i.c));
    const rest = items.filter(i => !AVG_CODES.includes(i.c));
    const ordered = [...avgs, ...rest];
    labels = ordered.map(i => AREA_NAMES[i.c] || i.c);
    values = ordered.map(i => i.v);
    drawBar(id, labels, values, ordered.map(i => AVG_CODES.includes(i.c) ? '#003865' : '#B9D6EE'));
  } else if (shape === 'timeseries') {
    const pts = rows.slice().sort((a, b) => a.TIME_PERIOD.localeCompare(b.TIME_PERIOD));
    labels = pts.map(r => r.TIME_PERIOD);
    values = pts.map(r => parseFloat(r.OBS_VALUE));
    seriesLabel = AREA_NAMES[(pinned.REF_AREA || [])[0]] || '';
    drawLine(id, labels, values, seriesLabel);
  } else { // bydim: one free dim
    const free = flow.dims.find(d => d !== 'REF_AREA' && (!pinned[d] || !pinned[d].length));
    const latest = new Map();
    for (const r of rows) {
      const k = r[free];
      const prev = latest.get(k);
      if (!prev || r.TIME_PERIOD > prev.TIME_PERIOD) latest.set(k, r);
    }
    const items = [...latest.values()]
      .map(r => ({ l: r[free + '_LABEL'] || r[free], v: parseFloat(r.OBS_VALUE) }))
      .filter(i => Number.isFinite(i.v)).sort((a, b) => b.v - a.v);
    labels = items.map(i => i.l);
    values = items.map(i => i.v);
    drawBar(id, labels, values, items.map(() => '#5E9FD4'));
  }

  // tools
  wrap.querySelector('[data-act="csv"]').onclick = () => {
    const head = 'label,value\n';
    const body = labels.map((l, i) => `"${String(l).replace(/"/g, '""')}",${values[i]}`).join('\n');
    const a = document.createElement('a');
    a.href = URL.createObjectURL(new Blob([head + body], { type: 'text/csv' }));
    a.download = `oecd-${flow.id.split('@').pop()}.csv`;
    a.click();
  };
  wrap.querySelector('[data-act="table"]').onclick = e => {
    const box = wrap.querySelector('.df-table-box');
    const show = box.style.display === 'none';
    box.style.display = show ? '' : 'none';
    e.target.textContent = show ? 'Hide table' : 'Show table';
    if (show && !box.innerHTML) {
      box.innerHTML = '<table><tr><th></th><th>Value</th></tr>' +
        labels.map((l, i) => `<tr><td>${esc(String(l))}</td><td>${values[i]}</td></tr>`).join('') + '</table>';
    }
  };
  scrollLog();
  return cov;
}

function drawBar(id, labels, values, colors) {
  const cv = document.getElementById(id);
  cv.parentElement.style.height = Math.max(160, labels.length * 16 + 50) + 'px';
  new Chart(cv, {
    type: 'bar',
    data: { labels, datasets: [{ data: values, backgroundColor: colors, borderWidth: 0 }] },
    options: {
      indexAxis: 'y', responsive: true, maintainAspectRatio: false,
      plugins: { legend: { display: false } },
      scales: { x: { ticks: { font: { size: 10 } } }, y: { ticks: { font: { size: 10 } } } },
    },
  });
}

function drawLine(id, labels, values, label) {
  const cv = document.getElementById(id);
  cv.parentElement.style.height = '210px';
  new Chart(cv, {
    type: 'line',
    data: { labels, datasets: [{ label, data: values, borderColor: '#0070CC', pointRadius: 2, borderWidth: 2 }] },
    options: {
      responsive: true, maintainAspectRatio: false,
      plugins: { legend: { display: !!label, labels: { font: { size: 10 } } } },
      scales: { x: { ticks: { font: { size: 9 } } }, y: { ticks: { font: { size: 10 } } } },
    },
  });
}

// ── deterministic core: execution with missing-data guard ────────
async function executeProposal(p, v) {
  const url = queryUrl(v.flow, v.pinned, p.start_year, p.end_year);
  botNote('Fetching from the OECD API…');
  let rows;
  try { rows = await fetchRows(url); }
  catch (e) { botSay('The OECD API request failed: ' + esc(e.message) + ' You can try again in a moment.'); return null; }

  if (!rows.length) {
    // MISSING-DATA GUARD: never show an empty chart. Relax each user-chosen
    // dimension in turn and report the first one whose relaxation yields data —
    // that dimension's chosen code is the blocker; list the codes that DO have data.
    const userDims = Object.keys(p.filters || {}).filter(d => d !== 'REF_AREA').reverse();
    let probeMsg = '';
    for (const probeDim of userDims.slice(0, 5)) {
      const probePinned = { ...v.pinned };
      delete probePinned[probeDim];
      try {
        const probeRows = await fetchRows(queryUrl(v.flow, probePinned, p.start_year, p.end_year));
        const have = [...new Set(probeRows.map(r => r[probeDim]))].filter(Boolean).slice(0, 12);
        if (have.length) {
          probeMsg = ` However, data exists for these ${probeDim} choices: ` +
            have.map(c => `“${(v.flow.codes[probeDim] || {})[c] || c}”`).join(', ') + '.';
          break;
        }
      } catch { /* probe is best-effort */ }
    }
    botSay(`That exact combination returned <strong>no data</strong> — nothing is displayed, because there is nothing to display.${probeMsg}`);
    return { empty: true, probeMsg };
  }
  const cov = displayResult(v.flow, v.pinned, rows, v.shape, url);
  return { empty: false, cov };
}

// ── confirmation card (fetch only on explicit user confirmation) ─
let pendingProposal = null;

function showConfirmCard(p, v) {
  pendingProposal = { p, v };
  const el = document.createElement('div');
  el.className = 'df-msg df-bot df-confirm';
  const dimBits = v.flow.dims
    .filter(d => d !== 'REF_AREA' && v.pinned[d] && (v.flow.codes[d] || {})[v.pinned[d][0]] && Object.keys(v.flow.codes[d] || {}).length > 1)
    .map(d => `<li>${d}: <strong>${v.pinned[d].map(c => esc((v.flow.codes[d] || {})[c] || c)).join(' + ')}</strong></li>`).join('');
  const areas = v.pinned.REF_AREA && v.pinned.REF_AREA.length
    ? v.pinned.REF_AREA.map(c => AREA_NAMES[c] || c).join(', ') : 'all countries with data';
  el.innerHTML = `<div class="df-conf-title">Ready to fetch</div>
    <div class="df-conf-name">${esc(v.flow.name)}</div>
    <ul class="df-conf-dims"><li>Countries: <strong>${esc(areas)}</strong></li>${dimBits}</ul>
    <button class="df-fetch-btn">Fetch this data</button>`;
  el.querySelector('.df-fetch-btn').onclick = async e => {
    e.target.disabled = true; e.target.textContent = 'Fetching…';
    const res = await executeProposal(p, v);
    e.target.closest('.df-confirm').classList.add('df-done');
    e.target.remove();
    if (res) {
      // tell the model what happened — coverage metadata only, never values
      const note = res.empty
        ? `[system note: the user fetched the proposed query; it returned ZERO observations.${res.probeMsg || ''} Suggest what to try instead — do not invent data.]`
        : `[system note: the user fetched the proposed query. It returned ${res.cov.obs} observations for ${res.cov.countries.length} countries, years ${res.cov.years[0]}–${res.cov.years[res.cov.years.length - 1]}. The chart and an auto-generated exact description are displayed. Briefly offer sensible follow-ups.]`;
      llmContinue(note);
    }
  };
  logEl().appendChild(el);
  scrollLog();
}

// ── LLM driver ───────────────────────────────────────────────────
let llmMessages = [];
let llmBusy = false;

const hasKey = () => !!localStorage.getItem(LS_KEY);

function systemPrompt() {
  const flowLines = Object.values(CAT.flows)
    .map(f => `${f.id} | ${f.name} | ${f.topic}`).join('\n');
  const countryLines = Object.entries(AREA_NAMES)
    .filter(([c]) => /^[A-Z]{3}$/.test(c) || AVG_CODES.includes(c))
    .map(([c, n]) => `${c}=${n}`).join(', ');
  return `You are the Data Finder of an OECD "Education at a Glance" dashboard. Your ONLY job is to help users find and fetch education statistics from the OECD Data Explorer (agencies OECD.EDU.IMEP — the Education at a Glance database — and OECD.EDU.ECS — the TALIS teacher survey).

STRICT SCOPE: The scope rule is about the TOPIC of the request, not about conversational form. If the user brings up a topic other than OECD education data (general questions, coding, politics, chit-chat beyond a greeting), politely decline in one sentence and restate what you can help with. But short conversational moves inside an ongoing data-finding exchange — "yes", "ok", "show me", "the second one", a country name, a level choice — are ALWAYS in scope: they continue the current task, so act on them (usually by calling propose_query). Never answer a confirmation with the scope refusal.

ANTI-HALLUCINATION RULES (absolute):
1. Only ever mention datasets, dimensions and codes that appear in the catalogue below or in get_flow_details results. Quote dataset names verbatim.
2. NEVER state or estimate any data value, ranking, or trend. The application fetches and displays data itself, with an automatically generated exact description. You only help select WHAT to fetch.
3. To display data you MUST call propose_query. If it validates, the app shows the user a confirmation card; the data is fetched only after the user clicks confirm. Never claim data was fetched or shown unless a [system note] confirms it.
4. If validation fails, fix your selection using only codes from get_flow_details.

CHOOSING THE MEASURE (important): when a dataset offers several units or measures, default to the one that is comparable across countries — a percentage (% of GDP, % of total expenditure, % of population/students) or a per-student / per-capita amount in USD PPP. Absolute totals and national-currency values are NOT comparable across countries; choose them only if the user explicitly asks for totals or national currency. Example: for "spending on school buildings", propose capital expenditure as % of total expenditure (or per student), not the raw amount. If two framings are equally sensible, pick one, propose it, and mention the other as a follow-up option.

CONVERSATION STYLE: Be brief (2-4 sentences). If the request is ambiguous about WHAT data is wanted, ask ONE clarifying question and list the closest available datasets (verbatim names). If nothing matches exactly, say so and propose the closest available data, clearly labelled as the closest alternative. Use plain language, not SDMX jargon.

NEVER ask "shall I show the data?" or "do you want me to fetch it?" — permission is built in: propose_query shows a confirmation card and the user decides by clicking "Fetch this data". When you know what the user wants, call propose_query immediately.

WORKFLOW: understand request → (get_flow_details on 1-3 candidates) → either ask ONE clarifying question or call propose_query directly → after the confirmation card, tell the user to press "Fetch this data".

Displayable shapes (propose_query enforces): (a) all countries compared, every other dimension pinned; (b) one country over time, everything pinned; (c) one country broken down by exactly one unpinned dimension. Time defaults: start_year 2000.

COUNTRY CODES (REF_AREA): ${countryLines}

CATALOGUE (id | name | topic):
${flowLines}`;
}

const TOOLS = [
  {
    name: 'get_flow_details',
    description: 'Get the dimensions and allowed codes (with labels) of one dataset from the catalogue. Call this before proposing a query on a dataset.',
    input_schema: {
      type: 'object',
      properties: { flow_id: { type: 'string', description: 'Dataset id exactly as in the catalogue' } },
      required: ['flow_id'],
    },
  },
  {
    name: 'propose_query',
    description: 'Propose a data query. The application validates it against the catalogue; if valid, the user is shown a confirmation card and decides whether to fetch. Returns validation errors to fix, if any.',
    input_schema: {
      type: 'object',
      properties: {
        flow_id: { type: 'string' },
        filters: {
          type: 'object',
          description: 'Map of DIMENSION -> code or array of codes, using only codes from get_flow_details. REF_AREA: omit for all countries, or set to one/more ISO3 codes.',
        },
        start_year: { type: 'integer' },
        end_year: { type: 'integer' },
        title: { type: 'string', description: 'Short plain-language title for the confirmation card' },
      },
      required: ['flow_id', 'filters'],
    },
  },
];

function runTool(name, input) {
  if (name === 'get_flow_details') {
    const f = flowById(input.flow_id);
    if (!f) return { error: `No dataset with id "${input.flow_id}" in the catalogue.` };
    const dims = {};
    for (const d of f.dims) {
      if (d === 'REF_AREA') { dims[d] = { note: `${f.areas.length} areas; use ISO3 codes or omit for all` }; continue; }
      const codes = f.codes[d] || {};
      const n = Object.keys(codes).length;
      dims[d] = n <= 60 ? codes
        : { note: `${n} codes — usually left unpinned (grouped) or pinned to a total`, sample: Object.fromEntries(Object.entries(codes).slice(0, 25)) };
      if ((d === 'UNIT_MEASURE' || d === 'MEASURE') && n > 1) {
        dims[d] = { reminder: 'prefer cross-country-comparable units (percentages, per-student/per-capita USD PPP) over absolute totals or national currency unless the user asked for totals', codes: dims[d] };
      }
    }
    return { id: f.id, name: f.name, topic: f.topic, dimensions_in_order: f.dims, codes: dims };
  }
  if (name === 'propose_query') {
    const v = validateProposal(input);
    if (!v.ok) return { valid: false, errors: v.errors };
    showConfirmCard(input, v);
    return {
      valid: true,
      presented_to_user: true,
      note: 'A confirmation card with a "Fetch this data" button is now shown. Tell the user to press it if they want the data. Do NOT claim any data has been fetched yet.',
      resolved_filters: Object.fromEntries(Object.entries(v.pinned).map(([d, cs]) => [d, cs.join('+')])),
      chart_shape: v.shape,
    };
  }
  return { error: 'unknown tool' };
}

async function llmCall() {
  const key = localStorage.getItem(LS_KEY);
  const model = localStorage.getItem(LS_MODEL) || DEFAULT_MODEL;
  const res = await fetch(ANTHROPIC_URL, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'x-api-key': key,
      'anthropic-version': '2023-06-01',
      'anthropic-dangerous-direct-browser-access': 'true',
    },
    body: JSON.stringify({
      model,
      max_tokens: 16000,
      system: [{ type: 'text', text: systemPrompt(), cache_control: { type: 'ephemeral' } }],
      tools: TOOLS,
      messages: llmMessages,
    }),
  });
  if (!res.ok) {
    const body = await res.json().catch(() => ({}));
    const msg = (body.error && body.error.message) || ('HTTP ' + res.status);
    if (res.status === 401) throw new Error('Your API key was rejected (401). Check it in the settings (⚙).');
    if (res.status === 429) throw new Error('Anthropic rate limit reached — wait a moment and retry.');
    throw new Error('Claude API error: ' + msg);
  }
  return res.json();
}

async function llmTurn() {
  for (let round = 0; round < MAX_TOOL_ROUNDS; round++) {
    const resp = await llmCall();
    // render text as it arrives per round
    for (const block of resp.content) {
      if (block.type === 'text' && block.text.trim()) botSay(mdLite(block.text));
    }
    if (resp.stop_reason !== 'tool_use') return;
    llmMessages.push({ role: 'assistant', content: resp.content });
    const results = [];
    for (const block of resp.content) {
      if (block.type !== 'tool_use') continue;
      let out;
      try { out = runTool(block.name, block.input || {}); }
      catch (e) { out = { error: String(e && e.message || e) }; }
      const failed = out && (out.error || out.valid === false);
      results.push({
        type: 'tool_result',
        tool_use_id: block.id,
        content: JSON.stringify(out),
        ...(failed ? { is_error: true } : {}),
      });
    }
    llmMessages.push({ role: 'user', content: results });
  }
  botSay('I had to stop — too many steps. Try rephrasing your request.');
}

async function llmSend(text) {
  llmMessages.push({ role: 'user', content: text });
  await llmDrive();
}

async function llmContinue(note) {
  llmMessages.push({ role: 'user', content: note });
  await llmDrive();
}

async function llmDrive() {
  if (llmBusy) return;
  llmBusy = true;
  typing(true);
  try { await llmTurn(); }
  catch (e) { botSay('⚠ ' + esc(e.message)); }
  finally { typing(false); llmBusy = false; }
}

// ── UI ───────────────────────────────────────────────────────────
const esc = s => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
const mdLite = s => esc(s).replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>').replace(/\n/g, '<br>');

const logEl = () => document.getElementById('dfLog');
const scrollLog = () => { const l = logEl(); if (l) l.scrollTop = l.scrollHeight; };

function bubble(cls, html) {
  const el = document.createElement('div');
  el.className = 'df-msg ' + cls;
  el.innerHTML = html;
  logEl().appendChild(el);
  scrollLog();
  return el;
}
const botSay = h => bubble('df-bot', h);
const botNote = t => bubble('df-bot df-note', esc(t));
const userEcho = t => bubble('df-user', esc(t));

function typing(on) {
  let t = document.getElementById('dfTyping');
  if (on && !t) {
    t = document.createElement('div');
    t.id = 'dfTyping';
    t.className = 'df-msg df-bot df-note';
    t.textContent = '…thinking';
    logEl().appendChild(t);
    scrollLog();
  } else if (!on && t) t.remove();
}

function refreshModeBadge() {
  const b = document.getElementById('dfMode');
  if (!b) return;
  b.textContent = hasKey()
    ? 'model: ' + (localStorage.getItem(LS_MODEL) || DEFAULT_MODEL).replace('claude-', '')
    : 'API key required — add it in the settings (⚙)';
}

function promptForKey() {
  document.getElementById('dfSettings').style.display = '';
  document.getElementById('dfKey').value = localStorage.getItem(LS_KEY) || '';
  document.getElementById('dfModel').value = localStorage.getItem(LS_MODEL) || DEFAULT_MODEL;
  botSay('This assistant needs an <strong>Anthropic API key</strong> to run. Paste yours above — it is stored only in this browser and sent only to api.anthropic.com. Haiku (the default model) keeps costs low.');
}

function mountUI() {
  const root = document.createElement('div');
  root.id = 'dfRoot';
  root.innerHTML = `
  <button id="dfFab" title="Data Finder — ask about the data">💬 Data&nbsp;Finder</button>
  <div id="dfPanel" style="display:none">
    <div class="df-head">
      <div>
        <div class="df-title">Data Finder</div>
        <div class="df-sub" id="dfMode"></div>
      </div>
      <button class="df-hbtn" id="dfGear" title="Settings">⚙</button>
      <button class="df-hbtn" id="dfClose" title="Close">✕</button>
    </div>
    <div class="df-settings" id="dfSettings" style="display:none">
      <label>Anthropic API key <input type="password" id="dfKey" placeholder="sk-ant-…"></label>
      <label>Model <select id="dfModel">${MODELS.map(([id, label]) => `<option value="${id}">${label}</option>`).join('')}</select></label>
      <div class="df-set-row">
        <button id="dfSaveKey">Save</button>
        <button id="dfClearKey">Remove key</button>
      </div>
      <div class="df-set-note">The key is stored only in this browser (localStorage) and sent only to api.anthropic.com. Haiku is the cheapest model and usually enough here — the app validates every dataset choice itself, so a wrong pick is caught and corrected. Switch up if it misunderstands your requests.</div>
    </div>
    <div class="df-log" id="dfLog"></div>
    <form class="df-inputrow" id="dfForm">
      <input id="dfInput" autocomplete="off" placeholder="e.g. How much do countries spend on school buildings?">
      <button type="submit">Send</button>
    </form>
  </div>`;
  document.body.appendChild(root);

  const panel = document.getElementById('dfPanel');
  document.getElementById('dfFab').onclick = async () => {
    panel.style.display = panel.style.display === 'none' ? 'flex' : 'none';
    if (panel.style.display !== 'none' && !logEl().childElementCount) {
      botNote('Loading the data catalogue…');
      try {
        await loadCatalog();
        logEl().innerHTML = '';
        botSay(`Hi! I help you find education data — <strong>${Object.keys(CAT.flows).length} datasets</strong> from the OECD Data Explorer (Education at a Glance + TALIS), including everything not shown in the dashboard pages. Describe what you’re looking for, in your own words.`);
        refreshModeBadge();
        if (!hasKey()) promptForKey();
      } catch (e) {
        botSay('⚠ Could not load the data catalogue: ' + esc(e.message));
      }
    }
  };
  document.getElementById('dfClose').onclick = () => { panel.style.display = 'none'; };
  document.getElementById('dfGear').onclick = () => {
    const s = document.getElementById('dfSettings');
    s.style.display = s.style.display === 'none' ? '' : 'none';
    document.getElementById('dfKey').value = localStorage.getItem(LS_KEY) || '';
    document.getElementById('dfModel').value = localStorage.getItem(LS_MODEL) || DEFAULT_MODEL;
  };
  document.getElementById('dfSaveKey').onclick = e => {
    e.preventDefault();
    const k = document.getElementById('dfKey').value.trim();
    if (k) localStorage.setItem(LS_KEY, k); else localStorage.removeItem(LS_KEY);
    localStorage.setItem(LS_MODEL, document.getElementById('dfModel').value);
    document.getElementById('dfSettings').style.display = 'none';
    refreshModeBadge();
    botNote(k ? 'API key saved — ask away.' : 'No key set — the assistant cannot run without one.');
  };
  document.getElementById('dfClearKey').onclick = e => {
    e.preventDefault();
    localStorage.removeItem(LS_KEY);
    document.getElementById('dfKey').value = '';
    refreshModeBadge();
    botNote('Key removed.');
  };
  document.getElementById('dfForm').onsubmit = async e => {
    e.preventDefault();
    const inp = document.getElementById('dfInput');
    const text = inp.value.trim();
    if (!text || !CAT) return;
    inp.value = '';
    userEcho(text);
    refreshModeBadge();
    if (!hasKey()) { promptForKey(); return; }
    await llmSend(text);
  };
}

if (typeof document !== 'undefined') {
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', mountUI);
  else mountUI();
}
