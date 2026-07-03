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

  const unit     = opts.unit ?? '';
  const decimals = opts.decimals ?? 1;
  const barHeight = opts.barH ?? 20;

  // Bar colors
  const bgColors = codes.map(c => {
    if (AVG_CODES.includes(c)) return '#003865';
    if (c === state.country)   return '#E87722';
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
              return fmt(v, decimals) + (unit ? ' ' + unit : '');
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
            font(ctx) {
              return codes[ctx.index] === state.country
                ? { size: 11.5, weight: '700' }
                : { size: 11.5, weight: '400' };
            },
            color: '#45525E',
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
          ticks: { font: { size: 11.5 }, color: '#45525E' },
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
          ticks: { font: { size: 11.5 }, color: '#45525E' },
        },
      },
    }),
  });

  _registry[canvasId] = chart;
  return chart;
}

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
