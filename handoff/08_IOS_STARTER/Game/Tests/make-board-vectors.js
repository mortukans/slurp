/* node make-board-vectors.js <path to gen.js> > board-vectors.json   Only needed when gen.js changes on purpose. */
const G = require(require('path').resolve(process.argv[2]));
const signature = l => [`${l.w}x${l.h}`, l.shape,
  l.noodles.map(n => [n.path.join('.'), n.dir, n.color, ...[n.dir2, n.tie, n.ice, n.hot].map(v => v === undefined ? '-' : v)].join(',')).join(';'),
  (l.toppings || []).map(t => t.kind + ':' + t.cells.join('.')).join(';')].join('|');
const daily = [], midnight = [];
for (const [y, m, d] of [[2027, 1, 1], [2027, 1, 2], [2027, 1, 3], [2027, 1, 4], [2027, 1, 5], [2027, 2, 28], [2027, 3, 14], [2027, 6, 30], [2027, 10, 31], [2027, 12, 25], [2028, 2, 29], [2028, 7, 1]])
  daily.push({ year: y, month: m, day: d, signature: signature(G.daily(y, m, d)) });
for (const seed of [77, 123456789]) for (const k of [0, 1, 4, 9])
  midnight.push({ seed, emptied: k, signature: signature(G.make(G.endlessSpec(Math.min(1, .06 + k * .085), (seed + k * 101) >>> 0), 14, .94)) });
process.stdout.write(JSON.stringify({ about: 'Boards made by gen.js. The Swift BoardFactory must give the same ones.', daily, midnight }, null, 1));
