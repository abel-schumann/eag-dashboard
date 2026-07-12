// Client-side glue for the Shiny EAG dashboard. Mirrors the interactive bits of
// js/ui.js: nav routing, chapter collapse, sidebar type-to-filter, toggle buttons,
// copy-link, and the mobile hamburger. State lives on the server (Shiny inputs);
// these handlers just report user intent and reflect server-pushed active state.

function eagGoPage(id) {
  Shiny.setInputValue('nav_click', id, { priority: 'event' });
  document.body.classList.remove('nav-open');
  eagSetActive(id);            // optimistic; server re-confirms via custom message
}

function eagToggle(btn) {
  const group = btn.closest('.pbtn-group');
  if (group) group.querySelectorAll('.pbtn').forEach(b => b.classList.toggle('active', b === btn));
  Shiny.setInputValue(btn.dataset.input, btn.dataset.value, { priority: 'event' });
}

function eagToggleChapter(el) {
  el.parentElement.classList.toggle('open');
}

// Type-to-filter the sidebar: hide non-matching page items and empty chapters.
function eagFilterNav(q) {
  q = (q || '').trim().toLowerCase();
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
  const cats = (flipped ? ya.data : xa.data) || [];
  const series = (opt.series || []).filter(s => s.type === 'bar' || s.type === 'line');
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
  document.querySelectorAll('.nav-item').forEach(i =>
    i.classList.toggle('active', i.getAttribute('data-page') === id));
  const item = document.querySelector('.nav-item[data-page="' + id + '"]');
  if (item) {
    const grp = item.closest('.nav-group');
    if (grp) grp.classList.add('open');
  }
}

// Clear the compare country (profile page banner button).
function eagClearCompare() {
  const sel = document.getElementById('selCompare');
  if (sel) { sel.value = ''; Shiny.setInputValue('compare', '', { priority: 'event' }); }
}

// Default the highlight country to the visitor's own country (parity with the JS app's
// geolocateDefault): only when the URL doesn't pin one; any failure silently keeps DEU.
function eagGeolocate() {
  if (new URLSearchParams(location.search).get('country')) return;
  fetch('https://ipapi.co/json/')
    .then(r => (r.ok ? r.json() : null))
    .then(j => {
      const code = j && j.country_code_iso3;
      const sel = document.getElementById('selCountry');
      if (!code || !sel || !sel.querySelector('option[value="' + code + '"]')) return;
      sel.value = code;
      Shiny.setInputValue('country', code, { priority: 'event' });
    })
    .catch(() => {});
}

document.addEventListener('DOMContentLoaded', () => {
  const btn = document.getElementById('btnMenu');
  if (btn) btn.addEventListener('click', () => document.body.classList.toggle('nav-open'));
  // jQuery is guaranteed by Shiny at DOMContentLoaded; shiny:connected fires after it.
  if (window.jQuery) jQuery(document).on('shiny:connected', eagGeolocate);
});

// Server pushes: reflect active page, and initialise the control-bar selects from
// the URL query string (?page=&country=&compare=) on first load.
Shiny.addCustomMessageHandler('setActive', function(id) { eagSetActive(id); });
Shiny.addCustomMessageHandler('setTitle', function(t) { document.title = t; });
Shiny.addCustomMessageHandler('initSelects', function(m) {
  const c = document.getElementById('selCountry');
  const cc = document.getElementById('selCompare');
  if (c && m.country) c.value = m.country;
  if (cc) cc.value = m.compare || '';
});
