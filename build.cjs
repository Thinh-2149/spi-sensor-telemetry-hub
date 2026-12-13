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

const day10Dir = 'experiments/day-10';
const day10Dist = 'dist/experiments/day-10';
if (process.env.GITHUB_ACTIONS === 'true') {
  const { execFileSync } = require('node:child_process');
  fs.mkdirSync('day10-verification', {recursive:true});
  execFileSync('iverilog', ['-g2012','-s','tb','-o','day10-verification/simulation',
    'rtl.sv','spi_master.sv','sync_fifo.sv','uart_8n1.sv',day10Dir+'/test.sv'], {stdio:'inherit'});
  const log = execFileSync('vvp', ['simulation'], {encoding:'utf8',cwd:'day10-verification'});
  const expected = fs.readFileSync(day10Dir+'/day10-vectors.csv','utf8').trim().split(/\r?\n/).slice(1);
  const findings = log.split(/\r?\n/).filter(line=>line.startsWith('ROW ')).map(line=>line.slice(4));
  if (!log.includes('PASS spi-hub-full-fifo-regression: 3298 vectors') ||
      expected.join('\n') !== findings.join('\n')) throw Error('Day 10 SPI Hub trace mismatch');
  fs.writeFileSync('day10-verification/simulation.log',log);
}
fs.mkdirSync(day10Dist,{recursive:true});
fs.copyFileSync(day10Dir+'/index.html',day10Dist+'/index.html');
