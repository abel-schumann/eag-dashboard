// charts.js — Chart.js 4 factory functions for the OECD EAG Dashboard.
// Chart is a global loaded from the CDN UMD bundle in index.html.

import { state } from './ui.js';
import { AREA_NAMES } from './catalog.js';

// ── Global Chart.js defaults ─────────────────────────────────────
Chart.defaults.font.family = "'Source Sans 3', sans-serif";

// ── Palette & constants ──────────────────────────────────────────
// Harmonised palette. Blue-anchored: 0 bright (primary), 1 navy (second series),
// 2 mid blue, 3 pale blue — indices 3->2->0 form the ordinal ramp used by level stacks.
// 4 muted purple (women in gender pairs), 5 grey, 6 ochre, 7 slate.
// Reserved OUTSIDE this palette: #E87722 highlight country, #00877A compare country,
// #C6002B errors only.
export const PALETTE = [
  '#0070CC', '#003865', '#5E9FD4', '#B9D6EE',
  '#8C6BB1', '#6D6E71', '#C8A227', '#94A8BB',
];

export const AVG_CODES = ['OECD', 'EU25', 'EU22', 'G20'];

// ── Internal chart registry ──────────────────────────────────────
const _registry = {};

// ── Helpers ──────────────────────────────────────────────────────

/** Resolve a display label for an area code. */
export function areaLabel(code) {
  return AREA_NAMES[code] || code;
}

/** Get the live Chart instance for a canvas (toolbar export). */
export function getChart(canvasId) {
  return _registry[canvasId] || null;
}

const HL_COLOR = '#E87722', CMP_COLOR = '#00877A', AXIS_COLOR = '#45525E';

// Whether an axis category — given either as a country code (barH) or as a display
// label (grouped/stacked pass area names) — is the highlight or the compare country.
function emphasis(idOrLabel) {
  const hl  = idOrLabel === state.country || idOrLabel === areaLabel(state.country);
  const cmp = !!state.country2 &&
    (idOrLabel === state.country2 || idOrLabel === areaLabel(state.country2));
  return { hl: !!hl, cmp };
}

// Scriptable tick color/font that emphasise the highlight (orange) and compare (teal)
// countries on a category axis. `get` maps a tick context to its code-or-label.
const tickColor = get => ctx => {
  const e = emphasis(get(ctx));
  return e.hl ? HL_COLOR : e.cmp ? CMP_COLOR : AXIS_COLOR;
};
const tickFont = get => ctx => {
  const e = emphasis(get(ctx));
  return { size: 11.5, weight: e.hl || e.cmp ? '700' : '400' };
};

// Faint band behind the highlight/compare country's row. Grouped and stacked bars are
// series-coloured (can't be recoloured per country), so this band is how the selected
// country stays visible on those charts. Registered per-chart on grouped/stacked.
const highlightBand = {
  id: 'highlightBand',
  beforeDatasetsDraw(chart) {
    const y = chart.scales.y, x = chart.scales.x;
    if (!y || !x) return;
    const labels = chart.data.labels || [];
    const band = y.height / Math.max(1, labels.length);
    const ctx = chart.ctx;
    labels.forEach((lab, i) => {
      const e = emphasis(lab);
      if (!e.hl && !e.cmp) return;
      const yc = y.getPixelForValue(i);
      ctx.save();
      ctx.fillStyle = e.hl ? 'rgba(232,119,34,0.12)' : 'rgba(0,135,122,0.12)';
      ctx.fillRect(x.left, yc - band / 2, x.right - x.left, band);
      ctx.restore();
    });
  },
};

/** Destroy an existing Chart instance on a canvas (if any). */
export function killChart(canvasId) {
  if (_registry[canvasId]) {
    _registry[canvasId].destroy();
    delete _registry[canvasId];
  }
}

/**
 * Sort items descending by value, pinning AVG_CODES to the TOP
 * in the order OECD → EU25 → EU22 → G20.
 * Items with null/undefined values go to the bottom.
 */
export function sortItems(items) {
  const avgOrder = AVG_CODES;
  const avgs = avgOrder
    .map(c => items.find(i => i.code === c))
    .filter(Boolean);
  const rest = items
    .filter(i => !AVG_CODES.includes(i.code))
    .slice()
    .sort((a, b) => {
      if (a.value == null && b.value == null) return 0;
      if (a.value == null) return 1;
      if (b.value == null) return -1;
      return b.value - a.value;
    });
  return [...avgs, ...rest];
}

/**
 * Number formatter — thousands separator + fixed decimals.
 * e.g. fmt(12345.678, 1) → "12,345.7"
 */
export function fmt(v, dec = 1) {
  if (v == null) return '—';
  return Number(v).toLocaleString('en', {
    minimumFractionDigits: dec,
    maximumFractionDigits: dec,
  });
}

/** Shared tooltip defaults used by every chart factory. */
function tooltipDefaults() {
  return {
    backgroundColor: '#14324E',
    titleFont: { size: 12, family: "'Source Sans 3', sans-serif" },
    bodyFont:  { size: 12, family: "'Source Sans 3', sans-serif" },
    padding: 8,
    cornerRadius: 4,
  };
}

/** Shared animation + responsiveness defaults. */
function baseOptions(extra = {}) {
  return {
    animation: { duration: 250 },
    responsive: true,
    maintainAspectRatio: false,
    ...extra,
  };
}

// ── barH ─────────────────────────────────────────────────────────
/**
 * Horizontal bar chart (single series).
 *
 * @param {string} canvasId
 * @param {{code:string, label?:string, value:number|null}[]} items
 * @param {{unit?:string, max?:number, color?:string, barH?:number, decimals?:number}} opts
 */
export function barH(canvasId, items, opts = {}) {
  killChart(canvasId);

  const sorted = sortItems(items);
  const labels = sorted.map(i => i.label ?? areaLabel(i.code));
  const codes  = sorted.map(i => i.code);
  const values = sorted.map(i => i.value ?? null);
  const years  = sorted.map(i => i.year ?? null);   // reference year per bar (may differ by country)

  const unit     = opts.unit ?? '';
  const decimals = opts.decimals ?? 1;
  const barHeight = opts.barH ?? 20;

  // Bar colors
  const bgColors = codes.map(c => {
    if (AVG_CODES.includes(c)) return '#003865';
    if (c === state.country)   return '#E87722';
    if (c === state.country2)  return '#00877A';
    return opts.color ?? '#B9D6EE';
  });

  // Canvas sizing
  const canvas = document.getElementById(canvasId);
  if (!canvas) return;
  const height = Math.max(240, sorted.length * barHeight + 60);
  if (canvas.parentElement) {
    canvas.parentElement.style.height = height + 'px';
  }

  const chart = new Chart(canvas, {
    type: 'bar',
    data: {
      labels,
      datasets: [{
        data: values,
        backgroundColor: bgColors,
        borderWidth: 0,
        borderRadius: 2,
        barPercentage: 0.75,
        categoryPercentage: 0.9,
      }],
    },
    options: baseOptions({
      indexAxis: 'y',
      plugins: {
        legend: { display: false },
        tooltip: {
          ...tooltipDefaults(),
          callbacks: {
            label(ctx) {
              const v = ctx.parsed.x;
              if (v == null) return '—';
              const y = years[ctx.dataIndex];
              return fmt(v, decimals) + (unit ? ' ' + unit : '') + (y ? '  (' + y + ')' : '');
            },
          },
        },
      },
      scales: {
        x: {
          max: opts.max ?? undefined,
          grid: { color: '#EEF1F4' },
          ticks: {
            font: { size: 11.5 },
            color: '#45525E',
            callback(v) {
              return Number(v).toLocaleString('en') + (unit ? ' ' + unit : '');
            },
          },
        },
        y: {
          grid: { display: false },
          ticks: {
            color: tickColor(ctx => codes[ctx.index]),
            font: tickFont(ctx => codes[ctx.index]),
          },
        },
      },
    }),
  });

  _registry[canvasId] = chart;
  return chart;
}

// ── groupedH ─────────────────────────────────────────────────────
/**
 * Horizontal grouped bar chart (multiple series).
 *
 * @param {string} canvasId
 * @param {string[]} labels           — category labels (e.g. country names)
 * @param {{label:string, data:(number|null)[], color?:string}[]} series
 * @param {{unit?:string, max?:number, barH?:number}} opts
 */
export function groupedH(canvasId, labels, series, opts = {}) {
  killChart(canvasId);

  const canvas = document.getElementById(canvasId);
  if (!canvas) return;

  const unit    = opts.unit ?? '';
  const barH    = opts.barH ?? 14;
  const height  = Math.max(240, labels.length * series.length * barH + 80);
  if (canvas.parentElement) {
    canvas.parentElement.style.height = height + 'px';
  }

  const datasets = series.map((s, i) => ({
    label: s.label,
    data: s.data,
    backgroundColor: s.color ?? PALETTE[i % PALETTE.length],
    borderWidth: 0,
    borderRadius: 2,
    barPercentage: 0.8,
    categoryPercentage: 0.85,
  }));

  const chart = new Chart(canvas, {
    type: 'bar',
    plugins: [highlightBand],
    data: { labels, datasets },
    options: baseOptions({
      indexAxis: 'y',
      plugins: {
        legend: {
          display: true,
          position: 'top',
          align: 'end',
          labels: {
            boxWidth: 10,
            font: { size: 11.5 },
            color: '#45525E',
          },
        },
        tooltip: {
          ...tooltipDefaults(),
          callbacks: {
            label(ctx) {
              const v = ctx.parsed.x;
              if (v == null) return ctx.dataset.label + ': —';
              return ctx.dataset.label + ': ' + fmt(v, 1) + (unit ? ' ' + unit : '');
            },
          },
        },
      },
      scales: {
        x: {
          max: opts.max ?? undefined,
          grid: { color: '#EEF1F4' },
          ticks: {
            font: { size: 11.5 },
            color: '#45525E',
            callback(v) { return Number(v).toLocaleString('en') + (unit ? ' ' + unit : ''); },
          },
        },
        y: {
          grid: { display: false },
          ticks: {
            color: tickColor(ctx => labels[ctx.index]),
            font: tickFont(ctx => labels[ctx.index]),
          },
        },
      },
    }),
  });

  _registry[canvasId] = chart;
  return chart;
}

// ── stackedH ─────────────────────────────────────────────────────
/**
 * Horizontal stacked bar chart.
 *
 * @param {string} canvasId
 * @param {string[]} labels
 * @param {{label:string, data:(number|null)[], color?:string}[]} series
 * @param {{unit?:string, max?:number, barH?:number}} opts
 */
export function stackedH(canvasId, labels, series, opts = {}) {
  killChart(canvasId);

  const canvas = document.getElementById(canvasId);
  if (!canvas) return;

  const unit   = opts.unit ?? '';
  const barH   = opts.barH ?? 14;
  const height = Math.max(240, labels.length * barH + 80);
  if (canvas.parentElement) {
    canvas.parentElement.style.height = height + 'px';
  }

  const datasets = series.map((s, i) => ({
    label: s.label,
    data: s.data,
    backgroundColor: s.color ?? PALETTE[i % PALETTE.length],
    borderWidth: 0,
    stack: 'stack',
  }));

  const chart = new Chart(canvas, {
    type: 'bar',
    plugins: [highlightBand],
    data: { labels, datasets },
    options: baseOptions({
      indexAxis: 'y',
      plugins: {
        legend: {
          display: true,
          position: 'top',
          align: 'end',
          labels: {
            boxWidth: 10,
            font: { size: 11.5 },
            color: '#45525E',
          },
        },
        tooltip: {
          ...tooltipDefaults(),
          mode: 'index',
          callbacks: {
            label(ctx) {
              const v = ctx.parsed.x;
              if (v == null) return ctx.dataset.label + ': —';
              return ctx.dataset.label + ': ' + fmt(v, 1) + (unit ? ' ' + unit : '');
            },
          },
        },
      },
      scales: {
        x: {
          stacked: true,
          max: opts.max ?? undefined,
          grid: { color: '#EEF1F4' },
          ticks: {
            font: { size: 11.5 },
            color: '#45525E',
            callback(v) { return Number(v).toLocaleString('en') + (unit ? ' ' + unit : ''); },
          },
        },
        y: {
          stacked: true,
          grid: { display: false },
          ticks: {
            color: tickColor(ctx => labels[ctx.index]),
            font: tickFont(ctx => labels[ctx.index]),
          },
        },
      },
    }),
  });

  _registry[canvasId] = chart;
  return chart;
}

// Event markers drawn on time-series charts (year -> label).
const EVENT_YEARS = { '2008': 'Financial crisis', '2020': 'COVID-19' };

const eventMarkers = {
  id: 'eventMarkers',
  afterDatasetsDraw(chart) {
    const xs = chart.scales.x;
    const ys = chart.scales.y;
    if (!xs || !ys) return;
    const ctx = chart.ctx;
    chart.data.labels.forEach((lab, i) => {
      const name = EVENT_YEARS[lab];
      if (!name) return;
      const x = xs.getPixelForValue(i);
      ctx.save();
      ctx.strokeStyle = 'rgba(109,110,113,0.45)';
      ctx.setLineDash([4, 4]);
      ctx.lineWidth = 1;
      ctx.beginPath();
      ctx.moveTo(x, ys.top);
      ctx.lineTo(x, ys.bottom);
      ctx.stroke();
      ctx.setLineDash([]);
      ctx.fillStyle = '#6D6E71';
      ctx.font = "10px 'Source Sans 3', sans-serif";
      ctx.textAlign = 'left';
      ctx.fillText(name, x + 4, ys.top + 10);
      ctx.restore();
    });
  },
};

// ── line ─────────────────────────────────────────────────────────
/**
 * Line / time-series chart.
 *
 * @param {string} canvasId
 * @param {string[]} labels           — x-axis labels (years)
 * @param {{label:string, data:(number|null)[], color?:string}[]} series
 * @param {{unit?:string, min?:number, height?:number}} opts
 */
export function line(canvasId, labels, series, opts = {}) {
  killChart(canvasId);

  const canvas = document.getElementById(canvasId);
  if (!canvas) return;

  const unit   = opts.unit ?? '';
  const height = opts.height ?? 320;
  if (canvas.parentElement) {
    canvas.parentElement.style.height = height + 'px';
  }

  const datasets = series.map((s, i) => {
    const color = s.color ?? PALETTE[i % PALETTE.length];
    return {
      label: s.label,
      data: s.data,
      borderColor: color,
      backgroundColor: color + '1A',   // ~10 % opacity fill
      pointRadius: 2,
      pointHoverRadius: 4,
      tension: 0.25,
      borderWidth: 2,
      fill: false,
    };
  });

  const chart = new Chart(canvas, {
    type: 'line',
    plugins: [eventMarkers],
    data: { labels, datasets },
    options: baseOptions({
      plugins: {
        legend: {
          display: true,
          position: 'top',
          align: 'end',
          labels: {
            boxWidth: 10,
            font: { size: 11.5 },
            color: '#45525E',
          },
        },
        tooltip: {
          ...tooltipDefaults(),
          mode: 'index',
          intersect: false,
          callbacks: {
            label(ctx) {
              const v = ctx.parsed.y;
              if (v == null) return ctx.dataset.label + ': —';
              return ctx.dataset.label + ': ' + fmt(v, 1) + (unit ? ' ' + unit : '');
            },
          },
        },
      },
      scales: {
        x: {
          grid: { color: '#EEF1F4' },
          ticks: { font: { size: 11.5 }, color: '#45525E' },
        },
        y: {
          min: opts.min ?? undefined,
          grid: { color: '#EEF1F4' },
          ticks: {
            font: { size: 11.5 },
            color: '#45525E',
            callback(v) { return Number(v).toLocaleString('en') + (unit ? ' ' + unit : ''); },
          },
        },
      },
    }),
  });

  _registry[canvasId] = chart;
  return chart;
}


// ── Panel toolbar (PNG / CSV / copy-link) ───────────────────────
// Delegated here because this module owns the chart registry.
function downloadBlob(blob, name) {
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = name;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 5000);
}

document.addEventListener('click', e => {
  const btn = e.target.closest('.ptool');
  if (!btn) return;
  const canvasId = btn.dataset.canvas;
  const chart = _registry[canvasId];
  const act = btn.dataset.act;

  if (act === 'link') {
    navigator.clipboard.writeText(location.href).then(() => {
      const old = btn.textContent;
      btn.textContent = 'Copied!';
      setTimeout(() => { btn.textContent = old; }, 1200);
    });
    return;
  }
  if (!chart) return;

  if (act === 'png') {
    // draw on a white background (chart canvas is transparent)
    const src = chart.canvas;
    const c = document.createElement('canvas');
    c.width = src.width; c.height = src.height;
    const ctx = c.getContext('2d');
    ctx.fillStyle = '#fff';
    ctx.fillRect(0, 0, c.width, c.height);
    ctx.drawImage(src, 0, 0);
    c.toBlob(b => downloadBlob(b, `oecd-eag-${canvasId.replace(/^ch-/, '')}.png`));
    return;
  }
  if (act === 'csv') {
    const labels = chart.data.labels || [];
    const ds = chart.data.datasets || [];
    const head = ['label', ...ds.map(d => `"${(d.label || 'value').replace(/"/g, '""')}"`)];
    const lines = [head.join(',')];
    labels.forEach((lab, i) => {
      lines.push([`"${String(lab).replace(/"/g, '""')}"`,
        ...ds.map(d => d.data[i] ?? '')].join(','));
    });
    downloadBlob(new Blob([lines.join('\n')], { type: 'text/csv' }),
      `oecd-eag-${canvasId.replace(/^ch-/, '')}.csv`);
  }
});
