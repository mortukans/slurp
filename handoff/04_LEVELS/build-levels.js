/* node levels/build-levels.js   -> levels.json, report.csv, report.md, test-vectors.json
   Generator: ../03_PLAYABLE_PROTOTYPE/src/gen.js   Rules and solver: ../03_PLAYABLE_PROTOTYPE/src/engine.js */
const fs = require('fs'), path = require('path'), E = require('../03_PLAYABLE_PROTOTYPE/src/engine.js'), G = require('../03_PLAYABLE_PROTOTYPE/src/gen.js');
const out = __dirname, only = process.argv[2] ? +process.argv[2] : 0;
const WORLDS = [
  { id: 1, name: 'Lantern Ramen', twist: 'topping', intro: 12, shapes: ['round', 'soft', 'bento'], special: ['gourd', 'cat', 'fish'], tops: ['fishcake', 'egg', 'mushroom'], pal: [0, 1, 6, 2, 4, 7, 3] },
  { id: 2, name: 'Trattoria Nonna Lu', twist: 'two', intro: 52, shapes: ['round', 'soft', 'bento'], special: ['heart', 'leaf', 'flower'], tops: ['tomato', 'meatball', 'mushroom'], pal: [0, 1, 2, 3, 7, 6, 5] },
  { id: 3, name: 'Pho Garden', twist: 'tie', intro: 102, shapes: ['round', 'soft', 'bento'], special: ['leaf', 'flower', 'cloud'], tops: ['lime', 'mushroom', 'meatball'], pal: [6, 1, 4, 0, 7, 5, 3] },
  { id: 4, name: 'Beach Udon Bar', twist: 'ice', intro: 152, shapes: ['round', 'soft', 'bento'], special: ['fish', 'star', 'cloud'], tops: ['prawn', 'lime', 'fishcake'], pal: [6, 7, 1, 0, 2, 5, 3] },
  { id: 5, name: 'Zero-G Noodles', twist: 'hot', intro: 202, shapes: ['round', 'soft', 'bento'], special: ['star', 'cat', 'flower'], tops: ['starcookie', 'egg', 'lime'], pal: [4, 0, 1, 2, 6, 7, 5] },
  { id: 6, name: 'Royal Banquet', twist: 'cloche', intro: 252, shapes: ['round', 'soft', 'bento'], special: ['crown', 'heart', 'gourd'], tops: ['prawn', 'egg', 'tomato'], pal: [0, 5, 1, 2, 4, 6, 3] }];
const SAW = [.62, .72, .80, .86, .92, .98, 1.03, 1.08, 1.14, 1.40];
const base = l => 8 + 3.4 * Math.pow(l, .64);
function target(l) { const W = WORLDS[((l - 1) / 50) | 0]; let t = base(l) * SAW[(l - 1) % 10]; if (l === W.intro) t = base(l) * .42; if (l === W.intro + 1) t = base(l) * .55; if (l === 23) t *= .7; if (l < 10) t *= .55 + .045 * l; return t; }

/* the three boards of the played tutorial, drawn by hand */
function hand(rows, noodles) { return { w: rows[0].length, h: rows.length, shape: 'hand', mask: rows, noodles }; }
const c = (w, ...xy) => { const a = []; for (let i = 0; i < xy.length; i += 2) a.push(xy[i + 1] * w + xy[i]); return a; };
const HAND = {
  1: hand(['1111', '1111', '1111', '1111'], [{ path: c(4, 3, 1, 2, 1, 1, 1, 1, 0, 2, 0), dir: 1, color: 0 }, { path: c(4, 0, 2, 1, 2, 2, 2, 2, 3), dir: 3, color: 1 }]),
  2: hand(['1111', '1111', '1111', '1111', '1111'], [{ path: c(4, 1, 1, 1, 2, 1, 3, 2, 3), dir: 0, color: 6 }, { path: c(4, 3, 0, 2, 0, 1, 0, 0, 0, 0, 1), dir: 1, color: 1 }, { path: c(4, 3, 4, 3, 3, 3, 2, 2, 2), dir: 2, color: 2 }]),
  3: hand(['11111', '11111', '11111', '11111', '11111'], [{ path: c(5, 2, 2, 3, 2, 4, 2, 4, 1), dir: 3, color: 0 }, { path: c(5, 0, 1, 0, 2, 0, 3, 1, 3), dir: 0, color: 1 }, { path: c(5, 2, 4, 1, 4, 0, 4), dir: 1, color: 6 }, { path: c(5, 4, 3, 3, 3, 2, 3), dir: 1, color: 2 }, { path: c(5, 4, 4, 3, 4), dir: 1, color: 7 }, { path: c(5, 1, 0, 2, 0, 3, 0, 3, 1, 2, 1), dir: 3, color: 4 }])
};
function pick(R, a) { return a[(R() * a.length) | 0]; }
function spec(l) {
  const W = WORLDS[((l - 1) / 50) | 0], R = G.rng(l * 7717 + 13), T = target(l), hard = l % 10 === 0, k = (l - 1) % 50;
  const n = T / (1.6 + .011 * T), len = 4 + 1.0 * Math.min(1, l / 150) + (R() - .5) * .8;
  let special = l > 14 && (hard ? T < 112 : l % 3 === 0) && n > 13, shape = special ? pick(R, W.special.filter(z => n < 26 || (z !== 'star' && z !== 'fish' && z !== 'gourd'))) : l < 12 ? pick(R, ['bento', 'soft', 'round']) : pick(R, W.shapes);
  const af = { round: .84, soft: .95, bento: 1, heart: .8, fish: .66, cat: .84, star: .5, flower: .76, leaf: .8, cloud: .8, gourd: .68, crown: .84 }[shape];
  const A = n * len / af / .985, ratio = shape === 'fish' ? .92 : 1.22 + (R() - .5) * .14; let w = Math.sqrt(A / ratio), h = w * ratio;
  w = Math.max(5, Math.min(12, Math.round(w))); h = Math.max(5, Math.min(16, Math.round(A / w)));
  const s = { w, h, shape, len, maxLen: Math.min(14, 7 + Math.round(l / 35)), curl: .2 + .6 * R(), tangle: hard ? 6.5 : 1.5 + 3 * R(), colors: W.pal.slice(0, l < 6 ? 4 : l < 20 ? 5 : 7) };
  const tw = [];
  const uses = (id, wd, p) => l >= WORLDS[wd - 1].intro && (W.id === wd ? (l <= WORLDS[wd - 1].intro + 4 || R() < p) : R() < p * .42) && !(l === W.intro && W.id !== wd);
  const top1 = W.tops[0], big = n > 14;
  if (uses('topping', 1, .7)) { tw.push('topping'); const m = l === 12 ? 1 : l < 23 ? 1 + (R() * 2 | 0) : 1 + (R() * 3 | 0); s.toppings = []; for (let i = 0; i < m; i++) s.toppings.push([1, 1, l < 23 ? 'fishcake' : pick(R, W.tops)]); if (l === 23 || (l > 23 && big && R() < .45)) s.toppings.unshift([2, 2, 'egg']); if (l === 23) s.toppings.length = 1; }
  if (uses('two', 2, .75)) { tw.push('two'); s.twos = l === 52 ? 1 : W.id === 2 ? 2 + (R() * 3 | 0) : 2; }
  if (uses('tie', 3, .75)) { tw.push('tie'); s.ties = l === 102 ? 1 : W.id === 3 ? 1 + (R() * 3 | 0) : 1; }
  if (uses('ice', 4, .75)) { tw.push('ice'); s.ice = l === 152 ? 1 : W.id === 4 ? 2 + (R() * 4 | 0) : 2; s.iceMax = l < 156 ? 6 : 18; }
  if (uses('hot', 5, .75)) { tw.push('hot'); s.hots = l === 202 ? 1 : W.id === 5 ? 1 + (R() * 3 | 0) : 1; s.hotSlack = l < 206 ? 4 : hard ? 1 : 2; s.hotMin = l === 202 ? 3 : 4; }
  if (uses('cloche', 6, .75)) { tw.push('cloche'); s.cloches = [big && R() < .5 ? [4, 4] : [3, 3]]; if (hard && w > 10) s.cloches.push([3, 3]); }
  return { s, T, hard, tw, W, n };
}
const key = b => b.w + 'x' + b.h + ':' + b.mask.join('') + '|' + b.noodles.map(n => n.path.join('.') + '>' + n.dir + (n.dir2 === undefined ? '' : '/' + n.dir2)).sort().join(' ');
const seen = new Set(), levels = [], rows = []; const t0 = Date.now();
for (let l = 1; l <= 300; l++) {
  if (only && l !== only) continue;
  let b, m, S = spec(l);
  if (HAND[l]) { b = HAND[l]; b.fill = b.noodles.reduce((a, n) => a + n.path.length, 0) / (b.w * b.h); m = G.measure(b); }
  else {
    let bv = 1e9; const N = S.hard ? 220 : l < 60 ? 160 : 100;
    for (let k = 0, got = 0; k < N * 3 && got < N; k++) {
      const q = G.board(Object.assign({}, S.s, { seed: (l * 1000003 + k * 7919) >>> 0 })); if (!q || seen.has(key(q)) || !E.solve(E.compile(q))) continue;
      const z = G.measure(q); if (!z || z.startFree < 2 && l < 20) continue; got++;
      const v = Math.abs(z.effort - S.T) / S.T + Math.max(0, .97 - q.fill) * 6; if (v < bv) { bv = v; b = q; m = z; }
    }
    if (!b) throw new Error('no board for level ' + l);
  }
  seen.add(key(b));
  const L = { id: l, world: S.W.id, shape: b.shape, w: b.w, h: b.h, hard: S.hard, safe: l <= 5, picture: ((l - 1) / 10) | 0, twists: HAND[l] ? [] : S.tw, mask: b.mask, noodles: b.noodles };
  if (l === S.W.intro) L.intro = S.W.twist; if (l === 23) L.intro = 'egg';
  if (b.toppings) L.toppings = b.toppings; if (b.cloches) L.cloches = b.cloches;
  const C = E.compile(L), sol = E.solve(C); L.effort = Math.round(m.effort * 10) / 10; levels.push(L);
  const lens = L.noodles.map(n => n.path.length);
  rows.push({ level: l, world: L.world, hard: L.hard ? 1 : 0, shape: L.shape, w: L.w, h: L.h, noodles: L.noodles.length, longest: Math.max(...lens), avg_len: (lens.reduce((a, v) => a + v, 0) / lens.length).toFixed(2), fill: (b.fill * 100).toFixed(1), twists: L.twists.join('+') || '-', effort: L.effort, target: S.T.toFixed(1), layers: m.layers, avg_free: m.avgFree.toFixed(2), start_free: m.startFree, solution_moves: sol ? sol.length : 0, solvable: sol ? 1 : 0 });
  if (l % 25 === 0) console.log(l, L.w + 'x' + L.h, L.shape, L.noodles.length, 'effort', L.effort, '/', S.T.toFixed(0), ((Date.now() - t0) / 1000).toFixed(0) + 's');
}
if (only) { console.log(JSON.stringify(levels[0]).slice(0, 600), rows[0]); process.exit(); }
fs.writeFileSync(path.join(out, 'levels.json'), JSON.stringify({ version: 1, worlds: WORLDS.map(w => ({ id: w.id, name: w.name, from: (w.id - 1) * 50 + 1, to: w.id * 50, twist: w.twist, introLevel: w.intro })), levels }).replace(/\{"id":/g, '\n{"id":'));
fs.writeFileSync(path.join(out, 'report.csv'), Object.keys(rows[0]).join(',') + '\n' + rows.map(r => Object.values(r).join(',')).join('\n') + '\n');
console.log('done', levels.length, 'unique', seen.size, 'bytes', fs.statSync(path.join(out, 'levels.json')).size);
