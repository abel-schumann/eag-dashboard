// UI core: state, hash router, sidebar nav, page lifecycle, small DOM helpers.
import { AREA_NAMES } from './catalog.js';

export const state = { page: 'overview', country: 'DEU', country2: null, params: {} };

const AVG_CODES = ['OECD', 'EU25', 'EU22', 'G20'];
// A selectable "country" is a plain ISO-3 code — this excludes averages and the many
// subnational entities (Canadian provinces, Spanish regions, US states, …).
const isCountry = c => /^[A-Z]{3}$/.test(c) && !AVG_CODES.includes(c);

// Set once a country is fixed by the URL or the user, so IP geolocation won't override it.
let countryPinned = false;

let NAV = null;      // chapters: [{id, label, color, pages: [{id, title}]}]
let PAGES = null;    // id -> {title, subtitle, render(), load()}
const rendered = new Set();

export function boot(nav, pages) {
  NAV = nav; PAGES = pages;
  buildSidebar();
  buildCountrySelect();
  buildCompareSelect();
  // mobile: hamburger slides the sidebar in/out; navigating closes it
  const btn = document.getElementById('btnMenu');
  if (btn) btn.addEventListener('click', () => document.body.classList.toggle('nav-open'));
  window.addEventListener('hashchange', route);
  route();
  geolocateDefault();
}

// Hash format: #/PAGE, #/PAGE/COUNTRY or #/PAGE/COUNTRY/COMPARE (e.g. #/A1/DEU/FRA) —
// links carry the whole comparison setup and are shareable.
function route() {
  const parts = location.hash.replace(/^#\/?/, '').split('/');
  const id = parts[0] || 'overview';
  const country = parts[1];
  if (country && AREA_NAMES[country]) {
    countryPinned = true;                       // explicit choice in the URL wins over geo-IP
    if (country !== state.country) {
      state.country = country;
      const sel = document.getElementById('selCountry');
      if (sel) sel.value = country;
    }
  }
  const cmp = parts[2];
  if (cmp && AREA_NAMES[cmp] && cmp !== state.country2) {
    state.country2 = cmp;
    const sel2 = document.getElementById('selCompare');
    if (sel2) sel2.value = cmp;
  }
  goPage(PAGES[id] ? id : 'overview', false);
}

const pageHash = id => '#/' + id + '/' + state.country + (state.country2 ? '/' + state.country2 : '');

export function goPage(id, push = true) {
  if (push && location.hash !== pageHash(id)) { location.hash = pageHash(id); return; }
  state.page = id;
  const main = document.getElementById('main');

  // lazy-render page container
  let el = document.getElementById('page-' + id);
  if (!el) {
    el = document.createElement('section');
    el.id = 'page-' + id;
    el.className = 'page';
    // chapter accent color cascades to panel kickers etc.
    const ch = NAV.find(c => c.pages.some(pg => pg.id === id));
    el.style.setProperty('--ch-color', ch ? ch.color : '#003865');
    // keep the site footer as the last child of <main>
    main.insertBefore(el, document.getElementById('main-ftr'));
  }
  if (!rendered.has(id)) {
    const p = PAGES[id];
    el.innerHTML = pageHeader(id, p) + p.render() + footNav(id);
    rendered.add(id);
  }
  document.querySelectorAll('.page').forEach(s => s.classList.toggle('active', s === el));
  // browser tab / history / bookmark title follows the page
  document.title = id === 'overview'
    ? 'Education at a Glance — OECD Interactive Dashboard'
    : PAGES[id].title + ' · Education at a Glance';
  syncSidebar(id);
  main.scrollTo(0, 0);
  PAGES[id].load().catch(e => console.error('[page ' + id + ']', e));
}

function pageHeader(id, p) {
  const ch = NAV.find(c => c.pages.some(pg => pg.id === id));
  const crumb = ch ? `${ch.label}` : 'Education at a Glance';
  return `<div class="page-hdr" style="--ch-color:${ch ? ch.color : '#003865'}">
    <div class="ph-crumb">${crumb}</div>
    <h1 class="ph-title">${id !== 'overview' ? `<span class="ph-code">${id}</span>` : ''}${p.title}</h1>
    ${p.subtitle ? `<p class="ph-sub">${p.subtitle}</p>` : ''}
  </div>`;
}

// Ordered flat page list (overview first, then chapters) for prev/next footer links.
function flatPages() {
  return [{ id: 'overview', title: 'Overview' },
          ...NAV.flatMap(ch => ch.pages)];
}

function footNav(id) {
  const flat = flatPages();
  const i = flat.findIndex(p => p.id === id);
  if (i < 0) return '';
  const prev = flat[i - 1];
  const next = flat[i + 1];
  const link = (p, cls) => p
    ? `<div class="fn-link ${cls}" data-page="${p.id}" onclick="_goPage('${p.id}')">
         <span class="fn-dir">${cls === 'fn-prev' ? '← Previous' : 'Next →'}</span>
         <span class="fn-title">${p.id !== 'overview' ? p.id + ' · ' : ''}${p.title}</span>
       </div>`
    : '<div class="fn-link fn-empty"></div>';
  return `<div class="page-footnav">${link(prev, 'fn-prev')}${link(next, 'fn-next')}</div>`;
}
window._goPage = id => goPage(id);

// ── sidebar ──
function buildSidebar() {
  const nav = document.getElementById('nav');
  nav.innerHTML = `
    <div class="nav-search">
      <input id="navFilter" type="search" placeholder="Find an indicator…" autocomplete="off">
    </div>
    <div class="nav-item nav-overview" data-page="overview">
      <span class="nav-badge" style="--ch-color:#003865">⌂</span>Overview</div>
    <div class="nav-item nav-overview" data-page="profile">
      <span class="nav-badge" style="--ch-color:#E87722">★</span>Country Profile</div>` +
    NAV.map(ch => `
    <div class="nav-group" id="grp-${ch.id}">
      <div class="nav-chapter" data-ch="${ch.id}">
        <span class="nav-badge" style="--ch-color:${ch.color}">${ch.id}</span>
        <span class="nav-chlabel">${ch.label}</span>
        <span class="nav-arrow">▾</span>
      </div>
      <div class="nav-pages">${ch.pages.map(p =>
        `<div class="nav-item" data-page="${p.id}"><span class="nav-code">${p.id}</span>${p.title}</div>`
      ).join('')}</div>
    </div>`).join('') +
    `<div class="nav-note">Private preview — this site is not indexed by search engines.</div>`;

  nav.addEventListener('click', e => {
    const item = e.target.closest('.nav-item');
    if (item) {
      goPage(item.dataset.page);
      document.body.classList.remove('nav-open');
      return;
    }
    const ch = e.target.closest('.nav-chapter');
    if (ch) ch.parentElement.classList.toggle('open');
  });

  // Type-to-filter: hide non-matching page items; hide chapters with no match.
  // Matches against page title, page id, and chapter label.
  document.getElementById('navFilter').addEventListener('input', e => {
    const q = e.target.value.trim().toLowerCase();
    document.querySelectorAll('.nav-group').forEach(grp => {
      const chLabel = grp.querySelector('.nav-chlabel').textContent.toLowerCase();
      let anyVisible = false;
      grp.querySelectorAll('.nav-item').forEach(item => {
        const hit = !q || item.textContent.toLowerCase().includes(q) || chLabel.includes(q);
        item.style.display = hit ? '' : 'none';
        if (hit) anyVisible = true;
      });
      grp.style.display = anyVisible ? '' : 'none';
      if (q && anyVisible) grp.classList.add('open');
    });
    document.querySelectorAll('.nav-overview').forEach(ov => {
      ov.style.display = !q || ov.textContent.toLowerCase().includes(q) ? '' : 'none';
    });
  });
}

function syncSidebar(id) {
  document.querySelectorAll('.nav-item').forEach(i =>
    i.classList.toggle('active', i.dataset.page === id));
  const ch = NAV.find(c => c.pages.some(pg => pg.id === id));
  if (ch) document.getElementById('grp-' + ch.id)?.classList.add('open');
}

// ── controls ──
function buildCountrySelect() {
  const sel = document.getElementById('selCountry');
  const entries = Object.entries(AREA_NAMES)
    .filter(([c]) => isCountry(c))
    .sort((a, b) => a[1].localeCompare(b[1]));
  sel.innerHTML = entries.map(([c, n]) =>
    `<option value="${c}"${c === state.country ? ' selected' : ''}>${n}</option>`).join('');
  sel.addEventListener('change', () => {
    state.country = sel.value;
    countryPinned = true;                        // user's choice wins over geo-IP
    // Reflect the country in the hash (shareable link); hashchange triggers reload.
    if (location.hash !== pageHash(state.page)) {
      location.hash = pageHash(state.page);
    } else {
      PAGES[state.page].load().catch(console.error);
    }
  });
}

// Default the highlight country to the visitor's own country, once, unless the URL or
// the user has already chosen one. Uses a free IP-geolocation API returning an ISO-3
// country code; any failure (offline, blocked, rate-limited) silently keeps the default.
async function geolocateDefault() {
  if (countryPinned) return;
  try {
    const res = await fetch('https://ipapi.co/json/');
    if (!res.ok) return;
    const code = (await res.json()).country_code_iso3;
    if (countryPinned || !code || !isCountry(code) || !AREA_NAMES[code] || code === state.country) return;
    state.country = code;
    const sel = document.getElementById('selCountry');
    if (sel) sel.value = code;
    PAGES[state.page].load().catch(console.error);
  } catch { /* keep the built-in default country */ }
}

function buildCompareSelect() {
  const sel = document.getElementById('selCompare');
  if (!sel) return;
  const entries = Object.entries(AREA_NAMES)
    .filter(([c]) => isCountry(c))
    .sort((a, b) => a[1].localeCompare(b[1]));
  sel.innerHTML = '<option value="">— none —</option>' + entries.map(([c, n]) =>
    `<option value="${c}">${n}</option>`).join('');
  sel.addEventListener('change', () => {
    state.country2 = sel.value || null;
    // reflect the comparison in the hash so the link stays shareable
    if (location.hash !== pageHash(state.page)) {
      location.hash = pageHash(state.page);
    } else {
      PAGES[state.page].load().catch(console.error);
    }
  });
}

// Clear the compare country (used by the profile page's compare banner).
window._clearCompare = () => {
  state.country2 = null;
  const sel = document.getElementById('selCompare');
  if (sel) sel.value = '';
  if (location.hash !== pageHash(state.page)) {
    location.hash = pageHash(state.page);
  } else {
    PAGES[state.page].load().catch(console.error);
  }
};

// Toggle-button group helper: pbtn('A1-view','stacked',this)
window._pbtn = (key, value, btn) => {
  btn.closest('.pbtn-group').querySelectorAll('.pbtn')
    .forEach(b => b.classList.toggle('active', b === btn));
  state.params[key] = value;
  PAGES[state.page].load().catch(console.error);
};

export const param = (key, dflt) => state.params[key] ?? dflt;

export function pbtnGroup(key, options, dflt) {
  return `<div class="pbtn-group">` + options.map(([v, label]) =>
    `<button class="pbtn${v === (state.params[key] ?? dflt) ? ' active' : ''}"
      onclick="_pbtn('${key}','${v}',this)">${label}</button>`).join('') + `</div>`;
}

// ── panel helpers ──
export function panel({ id, kicker, title, note, source, controls = '', tall = false }) {
  return `<div class="panel${tall ? ' panel-tall' : ''}">
    <div class="panel-head">
      <div>
        ${kicker ? `<div class="panel-kicker">${kicker}</div>` : ''}
        <h3 class="panel-title">${title}</h3>
        ${note ? `<div class="panel-note">${note}</div>` : ''}
      </div>
      ${controls}
    </div>
    <div class="panel-body">
      <div class="chart-wrap"><canvas id="ch-${id}"></canvas></div>
      <div class="loading" id="ld-${id}"><div class="spinner"></div>Loading OECD data…</div>
    </div>
    <div class="panel-foot">
      ${source ? `<div class="panel-src">Source: ${source}</div>` : '<div class="panel-src"></div>'}
      <div class="panel-tools">
        <button class="ptool" data-act="png" data-canvas="ch-${id}" title="Download chart as PNG">PNG</button>
        <button class="ptool" data-act="csv" data-canvas="ch-${id}" title="Download plotted data as CSV">CSV</button>
        <button class="ptool" data-act="link" data-canvas="ch-${id}" title="Copy link to this view">Link</button>
      </div>
    </div>
  </div>`;
}

export function loader(id, on) {
  const el = document.getElementById('ld-' + id);
  if (el) el.style.display = on ? 'flex' : 'none';
  const ch = document.getElementById('ch-' + id);
  if (ch) ch.style.visibility = on ? 'hidden' : 'visible';
}

export function error(id, msg) {
  const el = document.getElementById('ld-' + id);
  if (el) {
    el.style.display = 'flex';
    el.innerHTML = `<div class="err">⚠ ${msg}</div>
      <button class="pbtn err-retry" onclick="_retryPage(this)">Retry</button>`;
  }
}

// Re-run the current page's load() (e.g. after an API rate-limit error).
window._retryPage = btn => {
  const panel = btn.closest('.panel-body');
  if (panel) {
    const ld = panel.querySelector('.loading');
    if (ld) ld.innerHTML = '<div class="spinner"></div>Loading OECD data…';
  }
  PAGES[state.page].load().catch(console.error);
};

export function statCard(id, value, suffix = '') {
  const el = document.getElementById(id);
  if (!el) return;
  el.querySelector('.stat-val').textContent =
    value === null || value === undefined ? '—' : value + suffix;
}
