// pele_phases: the same split as phases.nim, for Pele's npm package: per type, the fastest of N
// rounds of Pele's `parse` on every case, and of its `render`. Run from the root of nimaki:
//
//   TZ=UTC node docs/devlog/data/what_next_for_speed/pele_phases.mjs [ROUNDS]
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
const pkg = process.env.PELE_PACKAGE ?? 'reference/npm/package';
const pele = await import(pathToFileURL(`${pkg}/dist/pele.js`).href);
const rounds = Number(process.argv[2] ?? 10);
const byType = new Map();
for (const c of JSON.parse(readFileSync('corpus/cases.json', 'utf8')).cases) {
  if (!byType.has(c.type)) byType.set(c.type, []);
  byType.get(c.type).push(c.source);
}
const options = { now: 1.7e12 };
const types = [...byType.keys()].sort((a, b) => a.toLowerCase().localeCompare(b.toLowerCase()));
let tp = 0, tr = 0;
for (const t of types) {
  const sources = byType.get(t);
  let bp = Infinity, br = Infinity;
  for (let r = 0; r < rounds; r++) {
    let s = performance.now();
    for (const x of sources) { try { pele.parse(x, options); } catch {} }
    bp = Math.min(bp, performance.now() - s);
    s = performance.now();
    for (const x of sources) { try { pele.render(x, options); } catch {} }
    br = Math.min(br, performance.now() - s);
  }
  tp += bp; tr += br;
  console.log(`${t.padEnd(15)}${String(sources.length).padStart(5)} cases  parse ${bp.toFixed(1).padStart(7)}  render ${br.toFixed(1).padStart(7)}  parse share ${String(Math.round(100 * bp / br)).padStart(3)}%`);
}
console.log(`pele phases: ${types.length} types, fastest of ${rounds} rounds (ms): parse ${tp.toFixed(1)}, render ${tr.toFixed(1)}, parse share ${Math.round(100 * tp / tr)}%`);
