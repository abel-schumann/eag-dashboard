// Exercise the production message handlers without a browser or OECD network calls.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const code = fs.readFileSync(path.join(__dirname, '../www/app.js'), 'utf8')
  .split('// Update source links and overview styling without replacing chart instances.')[1];
assert.ok(code, 'production handlers exist');
const handlers = {}, elements = new Map();
const labels = ['France', 'OECD average', 'Germany'];
const original = labels.map((label, i) => ({value: [20 + i * 15, label], year: 2022 + i,
  itemStyle: {color: '#old'}, name: label}));
const before = structuredClone(original);
let update;
const instance = {getOption: () => ({yAxis: [{data: labels}], series: [{data: original}]}),
  setOption: patch => { update = patch; }};
const chart = {id: 'ch_ov_tert'};
elements.set(chart.id, chart);
const node = () => ({children: [], replaceChildren(...children) { this.children = children; },
  append(child) { this.children.push(child); }});
const document = {getElementById: id => elements.get(id), createElement: node,
  createTextNode: text => ({textContent: text})};
const Shiny = {addCustomMessageHandler: (id, fn) => { handlers[id] = fn; }};
const echarts = {getInstanceByDom: el => el === chart ? instance : null};
const window = {Shiny, echarts};
vm.runInNewContext(code, {window, document, Shiny, echarts});
const message = {country: 'Germany', compare: 'France', averages: ['OECD average'],
  highlightColor: 'orange', compareColor: 'teal', averageColor: 'navy', barColor: 'blue', axisColor: 'grey'};
handlers.overviewHighlight(message);
assert.deepEqual(Array.from(update.series[0].data, p => p.itemStyle.color), ['teal', 'navy', 'orange']);
assert.deepEqual(Array.from(update.series[0].data, p => [...p.value]), original.map(p => [...p.value]));
assert.deepEqual(Array.from(update.series[0].data, p => p.year), original.map(p => p.year));
assert.deepEqual(original, before, 'cached widget data remain untouched');
handlers.overviewHighlight({...message, compare: ''});
assert.equal(update.series[0].data[0].itemStyle.color, 'blue', 'clearing comparison restores the default');
assert.equal(update.series[0].data[1].itemStyle.color, 'navy', 'clearing comparison preserves aggregate colour');

handlers.panelSources({id: 'ch_ov_tert', sources: [{label: 'Attainment', url: 'https://data-explorer.oecd.org/vis?df[id]=attainment'}]});
const footer = node();
elements.set('ch_ov_tert-source', footer);
window.eagApplyPanelSources('ch_ov_tert');
assert.equal(footer.children[1].href, 'https://data-explorer.oecd.org/vis?df[id]=attainment');
assert.equal(footer.children[1].target, '_blank');
const replacement = node();
elements.set('ch_ov_tert-source', replacement);
window.eagApplyPanelSources('ch_ov_tert');
assert.equal(replacement.children[1].href, footer.children[1].href, 'source links survive page reinsertion');
console.log('CHART UPDATE CHECKS PASS');
