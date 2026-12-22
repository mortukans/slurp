/* node levels/make-reports.js   -> report.md and test-vectors.json, from the finished levels.json. Also re-checks every level from scratch. */
const fs = require('fs'), path = require('path'), E = require('../03_PLAYABLE_PROTOTYPE/src/engine.js'), D = __dirname, J = JSON.parse(fs.readFileSync(path.join(D, 'levels.json'))), LV = J.levels, out = [];
let bad = []; const keys = new Set(), sols = [];
for (const L of LV) {
  const C = E.compile(L), used = new Set(), w = L.w; // structure checks
  for (const n of L.noodles) {
    if (n.path.length < 2) bad.push([L.id, 'short noodle']);
    n.path.forEach((c, k) => { if (used.has(c) || !C.mask[c]) bad.push([L.id, 'cell clash ' + c]); used.add(c); if (k) { const p = n.path[k - 1], d = Math.abs(p % w - c % w) + Math.abs((p / w | 0) - (c / w | 0)); if (d !== 1) bad.push([L.id, 'path jump']); } });
    const rays = [E.rayFrom(L.w, L.h, n.path[0], n.dir)]; if (n.dir2 !== undefined) rays.push(E.rayFrom(L.w, L.h, n.path[n.path.length - 1], n.dir2));
    for (const r of rays) { if (r.some(c => n.path.includes(c))) bad.push([L.id, 'own body in the way out']); let o = false; for (const c of r) { if (!C.mask[c]) o = true; else if (o) bad.push([L.id, 'way out crosses the bowl twice']); } }
  }
  for (const t of (L.toppings || [])) for (const c of t.cells) { if (used.has(c)) bad.push([L.id, 'topping clash']); used.add(c); }
  const s = E.solve(C); if (!s) bad.push([L.id, 'not solvable']); sols.push(s); keys.add(L.w + '|' + L.mask.join('') + '|' + L.noodles.map(n => n.path.join('.') + n.dir).sort().join(' '));
}
if (keys.size !== LV.length) bad.push(['duplicates', LV.length - keys.size]);
/* test vectors: one move, before and after, picked to cover every rule */
const V = [], need = { slurp: 4, bonkNoodle: 4, bonkTopping: 3, bonkCloche: 2, bonkTied: 2, tieSlurp: 3, twoOther: 3, frozen: 3, thaw: 3, burn: 2, pop: 3, lift: 2, covered: 2, won: 2, lost: 2, safe: 1, pluck: 2, revive: 1 };
const put = (kind, level, before, move, r) => { if ((need[kind] || 0) > 0) { need[kind]--; V.push({ rule: kind, level: level.id, before, move, events: r.events, after: r.state }); return true; } };
function rnd(a) { return () => { a = (a * 48271) % 2147483647; return a / 2147483647; }; }
for (const L of LV) {
  if (!Object.values(need).some(v => v > 0)) break; if (L.id % 2 && L.id > 6 && !L.intro) continue; const C = E.compile(L), R = rnd(L.id * 31 + 7); let s = E.start(C);
  for (let k = 0; k < 400 && s.status === 'play'; k++) {
    const alive = []; for (let i = 0; i < C.n; i++) if (s.alive[i]) alive.push(i); const free = E.freeList(C, s), pickBad = R() < .22, i = pickBad ? alive[R() * alive.length | 0] : free[R() * free.length | 0] ?? alive[0], end = C.rays[i].length > 1 && R() < .5 ? 1 : 0, r = E.tap(C, s, i, end), m = { type: 'tap', i, end }, T = r.events.map(e => e.type), b = r.events.find(e => e.type === 'bonk'), sl = r.events.filter(e => e.type === 'slurp');
    if (T.includes('won')) put('won', L, s, m, r); else if (T.includes('burn')) put('burn', L, s, m, r); else if (T.includes('lost')) { put('lost', L, s, m, r); if (need.revive > 0) { need.revive--; V.push({ rule: 'revive', level: L.id, before: r.state, move: { type: 'revive', hearts: 2 }, events: [], after: E.revive(r.state, 2) }); } } else if (T.includes('lift')) put('lift', L, s, m, r); else if (T.includes('pop')) put('pop', L, s, m, r); else if (T.includes('thaw')) put('thaw', L, s, m, r);
    else if (sl.length > 1) put('tieSlurp', L, s, m, r); else if (sl.length && sl[0].end !== end) put('twoOther', L, s, m, r); else if (T[0] === 'frozen') put('frozen', L, s, m, r); else if (T[0] === 'covered') put('covered', L, s, m, r);
    else if (b) { if (L.safe) put('safe', L, s, m, r); else if (b.who !== b.i) put('bonkTied', L, s, m, r); else put(b.by === 'noodle' ? 'bonkNoodle' : b.by === 'topping' ? 'bonkTopping' : 'bonkCloche', L, s, m, r); } else if (sl.length) put('slurp', L, s, m, r);
    if (need.pluck > 0 && k === 3 && R() < .3) { const p = E.pluck(C, r.state, alive.find(q => r.state.alive[q] && E.exitEnd(C, r.state, q, 0) < 0) ?? -1); if (p.events.length) put('pluck', L, r.state, { type: 'pluck', i: p.events[0].i }, p); }
    s = r.state; if (s.hearts === 1 && need.lost <= 0) s = E.revive(s, 3);
  }
}
for (const L of LV) { if (!L.cloches || need.bonkCloche <= 0) continue; const C = E.compile(L); let s = E.start(C, 3); while (s.status === 'play' && need.bonkCloche > 0) { const i = s.alive.findIndex((a, q) => a && !E.covered(C, s, q) && !E.frozen(C, s, q) && C.rays[q].length === 1 && (E.blocker(C, s, q, 0) || {}).kind === 'cloche'); if (i >= 0) { put('bonkCloche', L, s, { type: 'tap', i, end: 0 }, E.tap(C, s, i, 0)); break; } const f = E.hint(C, s); s = E.tap(C, s, f.i, f.end).state; } }
const pickS = [1, 2, 3, 12, 20, 23, 52, 60, 78, 102, 130, 152, 175, 202, 220, 240, 252, 270, 290, 300];
fs.writeFileSync(path.join(D, 'test-vectors.json'), JSON.stringify({ about: 'before + move must give exactly events + after. Solutions replay from a fresh start with 3 hearts and must end with status won and 0 mistakes. Cells are y*w+x. Directions 0 up, 1 right, 2 down, 3 left.', cases: V, solutions: pickS.map(id => ({ level: id, moves: sols[id - 1] })) }).replace(/\{"rule"/g, '\n{"rule"').replace(/\{"level":(\d+),"moves"/g, '\n{"level":$1,"moves"'));
const rows = fs.readFileSync(path.join(D, 'report.csv'), 'utf8').trim().split('\n').map(r => r.split(',')), H = rows.shift(), R = rows.map(r => Object.fromEntries(H.map((h, i) => [h, r[i]]))), avg = (a, k) => (a.reduce((x, r) => x + +r[k], 0) / a.length);
let md = `# Level report\n\nMade by \`node levels/build-levels.js\` and \`node levels/make-reports.js\`.\n\n- Levels: ${LV.length}. Solvable with no mistakes: ${sols.filter(Boolean).length}. Duplicates: ${LV.length - keys.size}. Structure errors: ${bad.length}.\n- Every level was solved again from the file by the same rules engine the game uses.\n- A noodle that leaves never blocks anything, so a free noodle stays free. That means a player can never get into a dead end. The only ways to lose are bumps and burned pepper noodles.\n- Test vectors: ${V.length} single moves covering ${new Set(V.map(v => v.rule)).size} rules, and ${pickS.length} full solutions.\n\n**effort** is the difficulty number: over a whole solve, add up (noodles left / noodles that can leave now). It is about how many noodles a player has to look at before finding a free one. It is averaged over 3 random orders. It is a model, not player data, so tune it with real fail rates after launch.\n\n| Levels | Board | Noodles | Effort, normal | Effort, hard | Free noodles on average |\n|---|---|---|---|---|---|\n`;
for (let a = 0; a < 300; a += 25) { const q = R.slice(a, a + 25), n = q.filter(r => r.hard === '0'), h = q.filter(r => r.hard === '1'); md += `| ${a + 1}-${a + 25} | ${Math.round(avg(q, 'w'))}x${Math.round(avg(q, 'h'))} | ${avg(q, 'noodles').toFixed(0)} | ${avg(n, 'effort').toFixed(0)} | ${avg(h, 'effort').toFixed(0)} | ${avg(q, 'avg_free').toFixed(1)} |\n`; }
md += `\n## One round of the saw-tooth, levels 131 to 141\n\n| Level | Effort | Shape | Rules |\n|---|---|---|---|\n` + R.slice(130, 141).map(r => `| ${r.level}${r.hard === '1' ? ' (Hard)' : ''} | ${r.effort} | ${r.shape} | ${r.twists} |`).join('\n');
const tw = {}; LV.forEach(l => l.twists.forEach(t => tw[t] = (tw[t] || 0) + 1)); md += `\n\n## How often each rule appears\n\n` + Object.entries(tw).map(([k, v]) => `- ${k}: ${v} levels, first in level ${LV.find(l => l.twists.includes(k)).id}`).join('\n') + `\n\nFull list per level: report.csv.\n`;
fs.writeFileSync(path.join(D, 'report.md'), md); console.log('vectors', V.length, 'left', JSON.stringify(Object.fromEntries(Object.entries(need).filter(e => e[1] > 0))), 'bad', bad.slice(0, 5), 'unique', keys.size);
