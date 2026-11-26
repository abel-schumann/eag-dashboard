// Client-side glue for the Shiny EAG dashboard. Mirrors the interactive bits of
// js/ui.js: nav routing, chapter collapse, sidebar type-to-filter, toggle buttons,
// copy-link, and the mobile hamburger. State lives on the server (Shiny inputs);
// these handlers just report user intent and reflect server-pushed active state.

// Open a page; `anchor` optionally names a chart to scroll to once it is rendered.
// Ctrl/Cmd/middle clicks on links fall through to the browser (new tab).
let eagPendingAnchor = null;
function eagGoPage(id, event, anchor) {
  if (event && (event.ctrlKey || event.metaKey || event.shiftKey || event.button === 1)) {
    const link = event.currentTarget && event.currentTarget.href;
    if (link) { window.open(link, '_blank', 'noopener'); return; }
  }
  if (event && typeof event.preventDefault === 'function') event.preventDefault();
  Shiny.setInputValue('nav_click', id, { priority: 'event' });
  eagSetNavOpen(false, document.body.classList.contains('nav-open'));
  eagSetActive(id);            // optimistic; server re-confirms via custom message
  eagPendingAnchor = anchor || null;
  const main = document.getElementById('main');
  if (main) main.scrollTop = 0;  // a new page always opens at its top
  window.setTimeout(() => {
    if (main) main.focus({ preventScroll: true });
  }, 0);
}

function eagScrollToAnchor() {
  if (!eagPendingAnchor) return;
  const el = document.getElementById(eagPendingAnchor);
  if (!el) return;
  eagPendingAnchor = null;
  const panel = el.closest('.panel') || el;
  window.setTimeout(() => panel.scrollIntoView({ block: 'start', behavior: 'smooth' }), 150);
}

function eagToggle(btn) {
  const group = btn.closest('.pbtn-group');
  if (group) group.querySelectorAll('.pbtn').forEach(b => {
    const active = b === btn;
    b.classList.toggle('active', active);
    b.setAttribute('aria-pressed', String(active));
  });
  Shiny.setInputValue(btn.dataset.input, btn.dataset.value, { priority: 'event' });
}

function eagToggleChapter(el) {
  const group = el.closest('.nav-group');
  if (!group) return;
  const open = !group.classList.contains('open');
  group.classList.toggle('open', open);
  el.setAttribute('aria-expanded', String(open));
  const pages = document.getElementById(el.getAttribute('aria-controls')) ||
    group.querySelector('.nav-pages');
  if (pages) pages.setAttribute('aria-hidden', String(!open));
}

// Type-to-filter the sidebar: hide non-matching page items and empty chapters.
// Pages match on their menu label, chapter, and the data-keywords the server attaches
// (chart titles, notes, button labels and synonyms); every word must match.
function eagFilterNav(q) {
  q = (q || '').trim().toLowerCase();
  const words = q.split(/\s+/).filter(Boolean);
  const matches = (item, extra) => {
    const text = (item.textContent + ' ' + (item.dataset.keywords || '') + ' ' + (extra || '')).toLowerCase();
    return words.every(w => text.includes(w));
  };
  let total = 0;
  document.querySelectorAll('.nav-group').forEach(grp => {
    const chLabel = grp.querySelector('.nav-chlabel').textContent.toLowerCase();
    let anyVisible = false;
    grp.querySelectorAll('.nav-item').forEach(item => {
      const hit = !q || matches(item, chLabel);
      item.style.display = hit ? '' : 'none';
      if (hit) { anyVisible = true; total++; }
    });
    grp.style.display = anyVisible ? '' : 'none';
    if (q && anyVisible) {
      grp.classList.add('open');
      const chapter = grp.querySelector('.nav-chapter');
      if (chapter) chapter.setAttribute('aria-expanded', 'true');
      const pages = grp.querySelector('.nav-pages');
      if (pages) pages.setAttribute('aria-hidden', 'false');
    }
  });
  document.querySelectorAll('.nav-overview').forEach(ov => {
    const hit = !q || matches(ov);
    ov.style.display = hit ? '' : 'none';
    if (hit) total++;
  });
  const none = document.getElementById('navNoResults');
  if (none) none.hidden = !q || total > 0;
}

// Build a CSV of the plotted data from a chart's live echarts option. echarts4r emits
// data points as {value: ["39.6","Germany"]} — value/category pairs of STRINGS — so:
// unwrap .value, drop the element equal to the category, Number() the rest.
function eagBuildCsv(el) {
  const inst = el && window.echarts && echarts.getInstanceByDom(el);
  if (!inst) return null;
  const opt = inst.getOption();
  const xa = (opt.xAxis && opt.xAxis[0]) || {};
  const ya = (opt.yAxis && opt.yAxis[0]) || {};
  const flipped = ya.type === 'category';
  const series = (opt.series || []).filter(s => ['bar', 'line', 'scatter'].includes(s.type));
  let cats = (flipped ? ya.data : xa.data) || [];
  if (!cats.length && xa.type === 'value') {
    // Trend charts use a numeric year axis: rows are the x values carried by the points.
    const raw = p => (p && typeof p === 'object' && !Array.isArray(p) && 'value' in p) ? p.value : p;
    const n = Math.max(0, ...series.map(s => (s.data || []).length));
    cats = Array.from({length: n}, (_, i) => {
      for (const s of series) { const v = raw((s.data || [])[i]); if (Array.isArray(v) && v[0] != null) return String(v[0]); }
      return '';
    });
  }
  if (!cats.length || !series.length) return null;
  // Each data item embeds its own category ({value: [v, cat]}), so read label AND
  // value from the item itself — immune to axis/index misalignment.
  const catSet = new Set(cats.map(String));
  const pick = (item, i) => {
    let v = item;
    if (v && typeof v === 'object' && !Array.isArray(v) && 'value' in v) v = v.value;
    let cat = cats[i];
    if (Array.isArray(v)) {
      const embedded = v.find(x => catSet.has(String(x)));
      if (embedded != null) cat = embedded;
      const cand = v.filter(x => x != null && x !== '' && String(x) !== String(cat) && isFinite(Number(x)));
      v = cand.length ? cand[cand.length - 1] : null;
    }
    const n = Number(v);
    return { cat: String(cat), val: (v == null || v === '' || isNaN(n)) ? '' : n };
  };
  const esc = s => '"' + String(s).replace(/"/g, '""') + '"';
  let idx = cats.map((c, i) => i);
  if (flipped) idx = idx.reverse();          // horizontal bars render bottom-up; export top-down
  const lines = [['label', ...series.map(s => esc(s.name || 'value'))].join(',')];
  idx.forEach(i => {
    const first = pick((series[0].data || [])[i], i);
    lines.push([esc(first.cat), ...series.map(s => pick((s.data || [])[i], i).val)].join(','));
  });
  return lines.join('\n');
}

// Download the plotted data of the panel's chart as CSV.
function eagPanelCsv(btn) {
  const el = btn.closest('.panel').querySelector('.echarts4r');
  const csv = eagBuildCsv(el);
  if (!csv) return;
  const blob = new Blob([csv], { type: 'text/csv' });
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = 'oecd-eag-' + ((el.id || 'chart').replace(/^ch_/, '')) + '.csv';
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 5000);
}

// Download the chart as a PNG (white background, 2x resolution).
function eagPanelPng(btn) {
  const el = btn.closest('.panel').querySelector('.echarts4r');
  const inst = el && window.echarts && echarts.getInstanceByDom(el);
  if (!inst) return;
  const a = document.createElement('a');
  a.href = inst.getDataURL({ type: 'png', pixelRatio: 2, backgroundColor: '#fff' });
  a.download = 'oecd-eag-' + ((el.id || 'chart').replace(/^ch_/, '')) + '.png';
  a.click();
}

function eagCopyLink(btn) {
  navigator.clipboard.writeText(location.href).then(() => {
    const old = btn.textContent;
    btn.textContent = 'Copied!';
    setTimeout(() => { btn.textContent = old; }, 1200);
  });
}

// Reflect the active page in the sidebar (highlight item, open its chapter).
function eagSetActive(id) {
  document.querySelectorAll('.nav-item').forEach(i => {
    const active = i.getAttribute('data-page') === id;
    i.classList.toggle('active', active);
    if (active) i.setAttribute('aria-current', 'page');
    else i.removeAttribute('aria-current');
  });
  const item = document.querySelector('.nav-item[data-page="' + id + '"]');
  if (item) {
    const grp = item.closest('.nav-group');
    if (grp) {
      grp.classList.add('open');
      const chapter = grp.querySelector('.nav-chapter');
      if (chapter) chapter.setAttribute('aria-expanded', 'true');
      const pages = grp.querySelector('.nav-pages');
      if (pages) pages.setAttribute('aria-hidden', 'false');
    }
  }
}

// Tall rankings repeat their value axis along the top (R/charts.R adds an empty second
// x-axis). Copy the bottom axis's computed scale onto it after every render.
window.eagSyncTopAxis = function (el) {
  const chart = el && window.echarts && echarts.getInstanceByDom(el);
  if (!chart) return;
  const sync = () => {
    const option = chart.getOption();
    if (!option.xAxis || option.xAxis.length < 2) return;
    const model = chart.getModel().getComponent('xAxis', 0);
    const scale = model && model.axis && model.axis.scale;
    if (!scale) return;
    const extent = scale.getExtent();
    const interval = scale.getInterval ? scale.getInterval() : undefined;
    const top = option.xAxis[1];
    if (top.min === extent[0] && top.max === extent[1] && top.interval === interval) return;
    chart.setOption({xAxis: [{}, {min: extent[0], max: extent[1], interval: interval}]});
  };
  if (!chart.__eagTopAxis) { chart.__eagTopAxis = true; chart.on('finished', sync); }
  sync();
};

// Text that refers to the highlight or compare country names it directly. Spans with
// class eag-hl / eag-cmp are filled from the country selectors; data-fallback is used
// while no country is selected.
function eagFillCountryNames() {
  const name = id => {
    const sel = document.getElementById(id);
    return sel && sel.value ? sel.options[sel.selectedIndex].text : '';
  };
  const hl = name('selCountry'), cmp = name('selCompare');
  // Only write changed text: unchanged writes would re-trigger the page observer.
  const put = (el, text) => { if (el.textContent !== text) el.textContent = text; };
  document.querySelectorAll('.eag-hl').forEach(el => put(el, hl || el.dataset.fallback || 'the selected country'));
  document.querySelectorAll('.eag-cmp').forEach(el => put(el, cmp || el.dataset.fallback || 'the comparison country'));
  const withCmp = hl && cmp && cmp !== hl;
  document.querySelectorAll('.eag-cmp-list').forEach(el => put(el, withCmp ? ', ' + cmp : ''));
  document.querySelectorAll('.eag-cmp-and').forEach(el => put(el, withCmp ? ' and ' + cmp : ''));
  eagUpdateLinks();
}

// Page links carry the current selection, so opening one in a new tab or copying it
// keeps the countries (the app reads ?page=&country=&compare=).
function eagUpdateLinks() {
  const value = id => { const s = document.getElementById(id); return s ? s.value : ''; };
  const country = value('selCountry'), compare = value('selCompare');
  document.querySelectorAll('a[data-page]').forEach(a => {
    const href = '?page=' + a.dataset.page + '&country=' + encodeURIComponent(country) +
      (compare ? '&compare=' + encodeURIComponent(compare) : '');
    if (a.getAttribute('href') !== href) a.setAttribute('href', href);
  });
}

// Clear the compare country (profile page banner button).
function eagClearCompare() {
  const sel = document.getElementById('selCompare');
  if (sel) { sel.value = ''; Shiny.setInputValue('compare', '', { priority: 'event' }); }
  eagFillCountryNames();
}

function eagSyncNavA11y() {
  const sidebar = document.getElementById('nav');
  if (!sidebar) return;
  const mobile = window.matchMedia('(max-width: 900px)').matches;
  if (mobile) {
    const open = document.body.classList.contains('nav-open');
    sidebar.setAttribute('aria-hidden', String(!open));
    if (open) sidebar.removeAttribute('inert');
    else sidebar.setAttribute('inert', '');
  } else {
    sidebar.removeAttribute('aria-hidden');
    sidebar.removeAttribute('inert');
  }
}

function eagSetNavOpen(open, restoreFocus = true) {
  const btn = document.getElementById('btnMenu');
  const overlay = document.getElementById('navOverlay');
  const sidebar = document.getElementById('nav');
  document.body.classList.toggle('nav-open', open);
  if (btn) btn.setAttribute('aria-expanded', String(open));
  if (overlay) overlay.setAttribute('aria-hidden', String(!open));
  if (sidebar) sidebar.classList.toggle('is-open', open);
  eagSyncNavA11y();
  if (open) {
    window.setTimeout(() => {
      const first = sidebar && sidebar.querySelector('input, a, button');
      if (first) first.focus();
    }, 0);
  } else if (restoreFocus && btn) {
    btn.focus({ preventScroll: true });
  }
}

function eagCloseNav() {
  eagSetNavOpen(false);
}

function eagNavFocusable() {
  const nav = document.getElementById('nav');
  if (!nav) return [];
  return [...nav.querySelectorAll('input, a, button')].filter(el =>
    !el.disabled && el.offsetParent !== null && !el.closest('[aria-hidden="true"]'));
}

document.addEventListener('DOMContentLoaded', () => {
  const btn = document.getElementById('btnMenu');
  const overlay = document.getElementById('navOverlay');
  eagSyncNavA11y();
  window.addEventListener('resize', eagSyncNavA11y);
  if (btn) btn.addEventListener('click', () =>
    eagSetNavOpen(!document.body.classList.contains('nav-open')));
  if (overlay) overlay.addEventListener('click', eagCloseNav);
  document.addEventListener('keydown', event => {
    if (event.key === 'Escape' && document.body.classList.contains('nav-open')) {
      event.preventDefault();
      eagCloseNav();
      return;
    }
    if (!document.body.classList.contains('nav-open')) return;
    if (event.key !== 'Tab') return;
    const focusable = eagNavFocusable();
    if (!focusable.length) return;
    const first = focusable[0];
    const last = focusable[focusable.length - 1];
    if (!document.getElementById('nav').contains(document.activeElement)) {
      event.preventDefault();
      first.focus();
    } else if (event.shiftKey && document.activeElement === first) {
      event.preventDefault();
      last.focus();
    } else if (!event.shiftKey && document.activeElement === last) {
      event.preventDefault();
      first.focus();
    }
  });
});

// Server pushes: reflect active page, and initialise the control-bar selects from
// the URL query string (?page=&country=&compare=) on first load.
Shiny.addCustomMessageHandler('setActive', function(id) { eagSetActive(id); });
Shiny.addCustomMessageHandler('setTitle', function(t) { document.title = t; });
Shiny.addCustomMessageHandler('initSelects', function(m) {
  const c = document.getElementById('selCountry');
  const cc = document.getElementById('selCompare');
  if (c) c.value = m.country || '';
  if (cc) cc.value = m.compare || '';
  eagFillCountryNames();
});
document.addEventListener('DOMContentLoaded', () => {
  ['selCountry', 'selCompare'].forEach(id => {
    const sel = document.getElementById(id);
    if (sel) sel.addEventListener('change', eagFillCountryNames);
  });
  eagFillCountryNames();
  // Page bodies arrive through renderUI, which inserts them asynchronously; fill in
  // country names whenever new content lands in the main area.
  const main = document.getElementById('main');
  if (main && window.MutationObserver) {
    let queued = false;
    new MutationObserver(() => {
      if (queued) return;
      queued = true;
      requestAnimationFrame(() => { queued = false; eagFillCountryNames(); eagScrollToAnchor(); });
    }).observe(main, { childList: true, subtree: true });
  }
});

// Update source links and overview styling without replacing chart instances.
(function () {
  let overviewStyle = null;
  const panelSources = new Map();
  window.eagApplyPanelSources = function (id) {
    const el = document.getElementById(id + '-source');
    const sources = panelSources.get(id);
    if (!el || !sources) return;
    el.replaceChildren(document.createTextNode('Source: '));
    sources.forEach((source, i) => {
      if (i) el.append(document.createTextNode(' · '));
      const a = document.createElement('a');
      a.href = source.url; a.textContent = 'OECD — ' + source.label;
      a.target = '_blank'; a.rel = 'noopener'; el.append(a);
    });
  };
  window.eagApplyOverviewHighlight = function (el) {
    if (!overviewStyle || !window.echarts) return;
    const chart = echarts.getInstanceByDom(el);
    if (!chart) return;
    const m = overviewStyle, option = chart.getOption();
    if (!option.yAxis || !option.yAxis[0] || !option.series || !option.series[0]) return;
    const labels = option.yAxis[0].data;
    const colour = label => m.averages.includes(label) ? m.averageColor :
      label === m.country ? m.highlightColor : label === m.compare ? m.compareColor : m.barColor;
    const data = option.series[0].data.map((point, i) => Object.assign({}, point,
      {itemStyle: Object.assign({}, point.itemStyle, {color: colour(labels[i])})}));
    chart.setOption({animationDurationUpdate: 250, series: [{data}], yAxis: [{axisLabel: {
      color: label => label === m.country ? m.highlightColor : label === m.compare ? m.compareColor : m.axisColor
    }}]});
  };
  function register() {
    Shiny.addCustomMessageHandler('overviewHighlight', function (message) {
      overviewStyle = message;
      ['ch_ov_tert', 'ch_ov_exp', 'ch_ov_mob'].forEach(id => {
        const el = document.getElementById(id);
        if (el) window.eagApplyOverviewHighlight(el);
      });
    });
    Shiny.addCustomMessageHandler('panelSources', function (message) {
      panelSources.set(message.id, message.sources);
      window.eagApplyPanelSources(message.id);
    });
  }
  if (window.Shiny) register();
  else document.addEventListener('DOMContentLoaded', register, {once: true});
})();
