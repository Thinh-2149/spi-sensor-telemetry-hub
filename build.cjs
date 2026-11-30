const fs = require('node:fs');
const signals = ["cs_n","sclk","miso","uart_tx","overflow"];
const values = new Map();
const watched = new Map();
const scopes = [];
const samples = [];
let readingHeader = true;
let changed = false;
let timestamp = 0;

function capture() {
  if (!changed) return;
  samples.push([timestamp, ...signals.map(signal => values.get(signal) ?? 'x')]);
  changed = false;
}

for (const line of fs.readFileSync('trace.vcd', 'utf8').split(/\r?\n/)) {
  if (readingHeader) {
    const fields = line.trim().split(/\s+/);
    if (fields[0] === '$scope') scopes.push(fields[2]);
    if (fields[0] === '$upscope') scopes.pop();
    if (fields[0] === '$var' && scopes.length === 1 && signals.includes(fields[4])) {
      const id = fields[3];
      watched.set(id, [...(watched.get(id) ?? []), fields[4]]);
    }
    if (fields[0] === '$enddefinitions') readingHeader = false;
    continue;
  }
  if (line.startsWith('#')) {
    capture();
    timestamp = Number(line.slice(1));
    continue;
  }
  if (!/^[b01xz]/i.test(line)) continue;
  const [value, id] = /^[bB]/.test(line) ? line.slice(1).split(/\s+/) : [line[0], line.slice(1)];
  for (const name of watched.get(id) ?? []) {
    if (values.get(name) !== value) changed = true;
    values.set(name, value);
  }
}
capture();
const known = new Set([...watched.values()].flat());
if (signals.some(signal => !known.has(signal)) || samples.length < 2) throw Error('VCD lacks expected trace samples');
const recorded = samples.length <= 64 ? samples : [...samples.slice(0, 32), ...samples.slice(-32)];
const input = fs.readFileSync('index.html', 'utf8');
const placeholder = 'const RTL_TRACE = null;';
if (!input.includes(placeholder)) throw Error('Missing RTL trace placeholder');
const trace = {signals, rows:recorded, total:samples.length};
fs.mkdirSync('dist', {recursive:true});
fs.writeFileSync('dist/index.html', input.replace(placeholder, 'const RTL_TRACE = '+JSON.stringify(trace)+';'));
fs.writeFileSync('trace.json', JSON.stringify(trace, null, 2));
