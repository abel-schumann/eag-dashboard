// SDMX data pipeline: key building, throttled fetch + CSV parse + cache, shaping helpers.
//
// The OECD public API sits behind Cloudflare bot management: cross-origin browser
// fetches carry no cookies and full Sec-Fetch bot signals, so they get a tiny request
// budget and are then 429'd — and those 429s carry no CORS headers, surfacing as opaque
// "Failed to fetch" TypeErrors after only a handful of requests. We therefore:
//  - on the deployed site, fetch via the same-origin /oecd proxy (functions/oecd/,
//    a Cloudflare Pages Function): server-side upstream requests + shared edge cache,
//    and 429s become readable statuses; on localhost (no functions runtime) we fetch
//    the API directly and rely on pacing,
//  - fall back to the other base when one is blocked, and retry with backoff,
//  - dedup concurrent identical queries and limit concurrency (2 in flight),
//  - persist successful responses in the Cache API (7 days) so revisits are free,
//    and serve a stale copy rather than an error when every fetch attempt fails.
import { SDMX_BASE, AGENCY, FLOWS } from './catalog.js';

const IS_LOCAL = ['localhost', '127.0.0.1', '[::1]'].includes(location.hostname);

const memCache = new Map();
const CACHE_NAME = 'eag-sdmx-v1';
const CACHE_TTL_MS = 7 * 24 * 3600 * 1000;

// Dims that get a default when present in a flow and not specified by the caller.
const DIM_DEFAULTS = { STATISTICAL_OPERATION: 'OBS' };

export function flowMeta(flowKey) {
  const f = FLOWS[flowKey];
  if (!f) throw new Error(`Unknown flow key: ${flowKey}`);
  return f;
}

// Build the dotted SDMX key from a filters object {DIM: code | [codes]}.
// Unspecified dims: auto-pin if the flow only ever uses one code, else wildcard.
export function buildKey(flowKey, filters = {}) {
  const f = flowMeta(flowKey);
  return f.dims.map(d => {
    let v = filters[d];
    if (v === undefined) v = DIM_DEFAULTS[d];
    if (v !== undefined && v !== null) {
      const codes = d === 'REF_AREA' ? f.areas : Object.keys(f.codes[d] || {});
      if (Array.isArray(v)) return v.filter(c => codes.includes(c)).join('+');
      return codes.includes(v) ? v : '';
    }
    if (d !== 'REF_AREA') {
      const codes = Object.keys(f.codes[d] || {});
      if (codes.length === 1) return codes[0];
    }
    return '';
  }).join('.');
}

// ── throttle: max 2 concurrent, min 250 ms between request starts ──
let inFlight = 0, lastStart = 0;
const waiters = [];
async function slot() {
  while (inFlight >= 2) await new Promise(r => waiters.push(r));
  inFlight++;
  const gap = lastStart + 250 - Date.now();
  if (gap > 0) await new Promise(r => setTimeout(r, gap));
  lastStart = Date.now();
}
function release() {
  inFlight--;
  const next = waiters.shift();
  if (next) next();
}

// Returns { body, fresh } or null. Expired entries are kept (not deleted) so they
// can be served as a stale fallback when every network attempt fails.
async function cachedGet(url) {
  try {
    const c = await caches.open(CACHE_NAME);
    const hit = await c.match(url);
    if (hit) {
      const t = Number(hit.headers.get('x-eag-cached-at'));
      return { body: await hit.text(), fresh: !!t && Date.now() - t < CACHE_TTL_MS };
    }
  } catch { /* Cache API unavailable (e.g. file://) */ }
  return null;
}

async function cachePut(url, body, status) {
  try {
    const c = await caches.open(CACHE_NAME);
    await c.put(url, new Response(body, {
      status: 200,
      headers: { 'x-eag-cached-at': String(Date.now()), 'x-eag-status': String(status) },
    }));
  } catch { /* quota or unavailable — ignore */ }
}

const MAX_RETRY = 2;   // three tries total, alternating base when deployed

// Fetch `path` trying the proxy first (deployed) and falling back to the direct
// API — one side may still have budget when the other is throttled.
async function fetchWithRetry(path, flowKey) {
  const bases = IS_LOCAL ? [SDMX_BASE] : ['/oecd', SDMX_BASE];
  for (let attempt = 0; ; attempt++) {
    const base = bases[attempt % bases.length];
    const url = `${base}/${path}`;
    let res;
    try {
      console.log('[sdmx]', flowKey, url);
      res = await fetch(url);
    } catch (e) {  // opaque CORS/network error — a CORS-header-less 429 or a dropped connection
      if (attempt >= MAX_RETRY) throw new Error('OECD API blocked the request (rate limiting) — wait a minute and press Retry');
      const wait = attempt === 0 ? 3000 : 12000;
      console.warn(`[sdmx] ${flowKey}: blocked/network error via ${base}, retry in ${wait} ms`);
      await new Promise(r => setTimeout(r, wait));
      continue;
    }
    // A static host without the Pages Function answers /oecd/* with an HTML 404 —
    // missing infrastructure, not "no data for this key": fall through to direct.
    if (base !== SDMX_BASE && res.status === 404 &&
        (res.headers.get('Content-Type') || '').includes('text/html')) {
      if (attempt >= MAX_RETRY) return res;
      continue;
    }
    if (res.status === 429 && attempt < MAX_RETRY) {
      const wait = Number(res.headers.get('Retry-After')) * 1000 || (attempt === 0 ? 3000 : 12000);
      console.warn(`[sdmx] ${flowKey}: 429 via ${base}, retry in ${wait} ms`);
      await new Promise(r => setTimeout(r, wait));
      continue;
    }
    return res;
  }
}

export function fetchData(flowKey, filters = {}, { start = '2010', end = '2025' } = {}) {
  const f = flowMeta(flowKey);
  const key = buildKey(flowKey, filters);
  const path = `data/${AGENCY},${f.id},${f.version}/${key}` +
    `?format=csvfilewithlabels&startPeriod=${start}&endPeriod=${end}`;
  const url = `${SDMX_BASE}/${path}`;   // canonical cache key, independent of base used
  if (memCache.has(url)) return memCache.get(url);

  // Store the in-flight promise so concurrent identical queries share one request;
  // drop it on failure so a Retry can refetch.
  const p = loadData(url, path, flowKey).catch(e => { memCache.delete(url); throw e; });
  memCache.set(url, p);
  return p;
}

async function loadData(url, path, flowKey) {
  const cached = await cachedGet(url);
  if (cached && cached.fresh) return parseCsv(cached.body);

  await slot();
  try {
    const res = await fetchWithRetry(path, flowKey);
    if (res.status === 404) {            // no data for this key
      cachePut(url, '', 404);
      return [];
    }
    if (res.status === 429) throw new Error('OECD API rate limit (HTTP 429) — wait a minute and press Retry');
    if (!res.ok) throw new Error(`OECD API error ${res.status} (${flowKey})`);
    const text = await res.text();
    const rows = parseCsv(text);
    console.log('[sdmx]', flowKey, rows.length, 'rows');
    cachePut(url, text, 200);
    return rows;
  } catch (e) {
    if (cached) {   // expired copy beats an error panel
      console.warn(`[sdmx] ${flowKey}: ${e.message} — serving stale cached copy`);
      return parseCsv(cached.body);
    }
    throw e;
  } finally {
    release();
  }
}

// ── CSV (csvfilewithlabels: code column followed by its label column) ──
function parseCsv(txt) {
  if (!txt) return [];
  const lines = txt.replace(/\r/g, '').split('\n').filter(l => l.trim());
  if (lines.length < 2) return [];
  const head = splitLine(lines[0]);
  // Label columns repeat or differ in case; disambiguate: keep code columns as-is,
  // expose label columns as <PREV_CODE_COL>_LABEL.
  const names = head.map((h, i) => {
    if (i > 0 && /^[A-Z0-9_]+$/.test(head[i - 1]) && !/^[A-Z0-9_]+$/.test(h)) {
      return head[i - 1] + '_LABEL';
    }
    return h;
  });
  return lines.slice(1).map(l => {
    const vs = splitLine(l);
    const o = {};
    names.forEach((n, i) => { o[n] = vs[i] ?? ''; });
    return o;
  });
}

function splitLine(s) {
  const out = []; let cur = '', q = false;
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (c === '"') { q = !q; continue; }
    if (c === ',' && !q) { out.push(cur); cur = ''; continue; }
    cur += c;
  }
  out.push(cur);
  return out;
}

// ── shaping helpers ──
export const val = r => {
  if (!r) return null;                  // missing row (e.g. Map.get miss) → gap
  const v = parseFloat(r.OBS_VALUE);
  return Number.isFinite(v) ? v : null;
};

// Most recent row per REF_AREA (rows already filtered to one series per area).
export function latestByArea(rows) {
  const m = new Map();
  for (const r of rows) {
    if (val(r) === null) continue;
    const prev = m.get(r.REF_AREA);
    if (!prev || r.TIME_PERIOD > prev.TIME_PERIOD) m.set(r.REF_AREA, r);
  }
  return m;
}

// Time series for one area: {years:[...], values:[...]}, year-sorted.
export function byYear(rows, area) {
  const pts = rows.filter(r => r.REF_AREA === area && val(r) !== null)
    .sort((a, b) => a.TIME_PERIOD.localeCompare(b.TIME_PERIOD));
  return { years: pts.map(r => r.TIME_PERIOD), values: pts.map(val) };
}

export const uniq = (rows, col) => [...new Set(rows.map(r => r[col]).filter(Boolean))];
