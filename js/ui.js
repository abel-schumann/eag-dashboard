// UI core: state, hash router, sidebar nav, page lifecycle, small DOM helpers.
import { AREA_NAMES } from './catalog.js';

export const state = { page: 'overview', country: 'DEU', params: {} };

const AVG_CODES = ['OECD', 'EU25', 'EU22', 'G20'];

let NAV = null;      // chapters: [{id, label, color, pages: [{id, title}]}]
let PAGES = null;    // id -> {title, subtitle, render(), load()}
const rendered = new Set();

export function boot(nav, pages) {
  NAV = nav; PAGES = pages;
  buildSidebar();
  buildCountrySelect();
  window.addEventListener('hashchange', route);
  route();
}

function route() {
  const id = (location.hash.replace(/^#\/?/, '') || 'overview');
  goPage(PAGES[id] ? id : 'overview', false);
}

export function goPage(id, push = true) {
  if (push && location.hash !== '#/' + id) { location.hash = '#/' + id; return; }
  state.page = id;
  const main = document.getElementById('main');

  // lazy-render page container
  let el = document.getElementById('page-' + id);
  if (!el) {
    el = document.createElement('section');
    el.id = 'page-' + id;
    el.className = 'page';
    main.appendChild(el);
  }
  if (!rendered.has(id)) {
    const p = PAGES[id];
    el.innerHTML = pageHeader(id, p) + p.render();
    rendered.add(id);
  }
  document.querySelectorAll('.page').forEach(s => s.classList.toggle('active', s === el));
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

// ── sidebar ──
function buildSidebar() {
  const nav = document.getElementById('nav');
  nav.innerHTML = `<div class="nav-item nav-overview" data-page="overview">
      <span class="nav-badge" style="--ch-color:#003865">⌂</span>Overview</div>` +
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
    </div>`).join('');

  nav.addEventListener('click', e => {
    const item = e.target.closest('.nav-item');
    if (item) { goPage(item.dataset.page); return; }
    const ch = e.target.closest('.nav-chapter');
    if (ch) ch.parentElement.classList.toggle('open');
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
    .filter(([c]) => !AVG_CODES.includes(c))
    .sort((a, b) => a[1].localeCompare(b[1]));
  sel.innerHTML = entries.map(([c, n]) =>
    `<option value="${c}"${c === state.country ? ' selected' : ''}>${n}</option>`).join('');
  sel.addEventListener('change', () => {
    state.country = sel.value;
    PAGES[state.page].load().catch(console.error);
  });
}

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
    ${source ? `<div class="panel-src">Source: ${source}</div>` : ''}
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
  if (el) { el.style.display = 'flex'; el.innerHTML = `<div class="err">⚠ ${msg}</div>`; }
}

export function statCard(id, value, suffix = '') {
  const el = document.getElementById(id);
  if (!el) return;
  el.querySelector('.stat-val').textContent =
    value === null || value === undefined ? '—' : value + suffix;
}
