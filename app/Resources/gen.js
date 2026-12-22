/* SLURP board generator. Same seed and settings always give the same board, in Node, in the browser and later in Swift.
   It works backwards: the noodle placed first leaves last. A new noodle is only allowed when its way out is clear at that moment,
   so every board can be solved by construction. The solver still checks every board afterwards. */
(function (root, make) {
  if (typeof module === 'object' && module.exports) module.exports = make(require('./engine.js'));
  else root.SlurpGen = make(root.SlurpEngine);
})(typeof self !== 'undefined' ? self : this, function (E) {
  'use strict';
  const DX = E.DX, DY = E.DY;
  function rng(seed) { let a = seed >>> 0; return function () { a = (a + 0x6D2B79F5) >>> 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }

  /* ---- bowl shapes: x and y run from -1 to 1 ---- */
  const inEll = (x, y, cx, cy, rx, ry) => ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1;
  function inPoly(x, y, P) { let c = false; for (let i = 0, j = P.length - 1; i < P.length; j = i++) if ((P[i][1] > y) !== (P[j][1] > y) && x < (P[j][0] - P[i][0]) * (y - P[i][1]) / (P[j][1] - P[i][1]) + P[i][0]) c = !c; return c; }
  const starPts = []; for (let i = 0; i < 10; i++) { const r = i % 2 ? .56 : 1.16, a = Math.PI * i / 5; starPts.push([r * Math.sin(a), .06 - r * Math.cos(a)]); }
  const SHAPES = {
    round: (x, y) => x * x + y * y <= 1.02,
    soft: (x, y) => x ** 4 + y ** 4 <= 1.12,
    bento: (x, y) => Math.abs(x) + Math.abs(y) <= 1.86,
    heart: (x, y) => { const X = x * 1.16, Y = -y * 1.12 + .14; return (X * X + Y * Y - 1) ** 3 - X * X * Y * Y * Y <= .05; },
    fish: (x, y) => inEll(x, y, -.32, 0, .72, .86) || (x > .2 && Math.abs(y) <= .26 + Math.max(0, x - .42) * 1.5 && !(x > .8 && Math.abs(y) < .16)),
    cat: (x, y) => inEll(x, y, 0, .2, 1.02, .84) || inPoly(x, y, [[-1, .1], [-.95, -1.02], [-.2, -.5]]) || inPoly(x, y, [[1, .1], [.95, -1.02], [.2, -.5]]),
    star: (x, y) => inPoly(x, y, starPts),
    flower: (x, y) => { const a = Math.atan2(y, x), r = Math.hypot(x, y); return r <= .87 + .15 * Math.cos(6 * a); },
    leaf: (x, y) => { const u = (x + y) / 1.414, v = (x - y) / 1.414; return (u / 1.34) ** 2 + (v / .84) ** 2 <= 1; },
    cloud: (x, y) => inEll(x, y, -.48, .18, .56, .72) || inEll(x, y, .5, .2, .54, .7) || inEll(x, y, .02, -.22, .62, .8) || (Math.abs(x) < .6 && y > 0 && y < .9),
    gourd: (x, y) => inEll(x, y, 0, .42, .98, .62) || inEll(x, y, 0, -.5, .68, .54),
    crown: (x, y) => y > .05 && Math.abs(x) <= .98 || inPoly(x, y, [[-1, .2], [-1, -.9], [-.38, -.15]]) || inPoly(x, y, [[-.55, .2], [0, -1.1], [.55, .2]]) || inPoly(x, y, [[1, .2], [1, -.9], [.38, -.15]])
  };
  function makeMask(shape, w, h) {
    const f = SHAPES[shape], m = new Uint8Array(w * h);
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) m[y * w + x] = f((x + .5) / w * 2 - 1, (y + .5) / h * 2 - 1) ? 1 : 0;
    // drop cells that hang on by one side only, they look broken on the rim
    for (let k = 0; k < 3; k++) for (let c = 0; c < w * h; c++) if (m[c]) { let n = 0; for (let d = 0; d < 4; d++) { const q = step(c, d, w, h); if (q >= 0 && m[q]) n++; } if (n < 2) m[c] = 0; }
    return m;
  }
  function step(c, d, w, h) { const x = c % w + DX[d], y = ((c / w) | 0) + DY[d]; return x < 0 || y < 0 || x >= w || y >= h ? -1 : y * w + x; }

  /* o: {w,h,shape,seed,len,maxLen,curl,tangle,toppings:[[cw,ch,kind]],ties,twos,ice,hots,cloches:[[cw,ch]],colors} */
  function board(o) {
    const R = rng(o.seed), full = makeMask(o.shape, o.w, o.h), ri = n => (R() * n) | 0;
    // cut empty rows and columns so the bowl always fills its space
    let x0 = o.w, x1 = -1, y0 = o.h, y1 = -1;
    for (let c = 0; c < o.w * o.h; c++) if (full[c]) { const x = c % o.w, y = (c / o.w) | 0; x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
    const w = x1 - x0 + 1, h = y1 - y0 + 1, N = w * h, mask = new Uint8Array(N);
    for (let c = 0; c < N; c++) mask[c] = full[((c / w | 0) + y0) * o.w + c % w + x0];
    const occ = new Int16Array(N), topOf = new Int16Array(N), lidOf = new Int16Array(N);
    let area = 0; for (let c = 0; c < N; c++) area += mask[c];
    const rays = new Array(N * 4).fill(null);          // null = not usable (the way out would cross the bowl twice)
    for (let c = 0; c < N; c++) if (mask[c]) for (let d = 0; d < 4; d++) {
      const r = E.rayFrom(w, h, c, d); let outside = false, ok = true;
      for (const q of r) { if (!mask[q]) outside = true; else if (outside) ok = false; }
      if (ok) rays[c * 4 + d] = r.filter(q => mask[q]);
    }
    const depth = new Int16Array(N); for (let c = 0; c < N; c++) if (mask[c]) { let m = 99; for (let d = 0; d < 4; d++) { let k = 0, q = c; while ((q = step(q, d, w, h)) >= 0 && mask[q]) k++; m = Math.min(m, k); } depth[c] = m; }
    // toppings and cloches first
    const toppings = [], cloches = [], near = {};
    function placeRect(cw, ch, min, max) {
      for (let k = 0; k < 80; k++) {
        const x = ri(w - cw + 1), y = ri(h - ch + 1), cells = []; let ok = true, dsum = 0;
        for (let j = 0; j < ch && ok; j++) for (let i = 0; i < cw; i++) { const c = (y + j) * w + x + i; if (!mask[c] || topOf[c] || lidOf[c]) { ok = false; break; } cells.push(c); dsum += depth[c]; }
        if (!ok) continue; dsum /= cells.length; if (dsum < min || dsum > max) continue;
        // no touching another topping or cloche
        for (const c of cells) for (let d = 0; d < 4; d++) { const q = step(c, d, w, h); if (q >= 0 && cells.indexOf(q) < 0 && (topOf[q] || lidOf[q] || !mask[q])) ok = false; }
        if (ok) return cells;
      }
      return null;
    }
    for (const [cw, ch] of o.cloches || []) { const c = placeRect(cw, ch, 1, 99); if (!c) return null; cloches.push({ cells: c }); for (const q of c) lidOf[q] = cloches.length; }
    for (const [cw, ch, kind] of o.toppings || []) { const c = placeRect(cw, ch, 1, 99); if (!c) return null; toppings.push({ kind, cells: c }); for (const q of c) topOf[q] = toppings.length; }
    const lidShut = cloches.map(() => false), topShut = toppings.map(() => false);
    const noodles = [], raySet = [];
    let cover = new Int16Array(N);                       // how many unblocked noodles look through this cell
    const freeCell = (c) => mask[c] && !occ[c] && !topOf[c];
    function rayClear(c, d, lidK) {
      const r = rays[c * 4 + d]; if (!r) return null;
      for (const q of r) { if (occ[q]) return null; if (topOf[q] && topShut[topOf[q] - 1]) return null; if (lidOf[q] && lidOf[q] - 1 !== lidK && lidShut[lidOf[q] - 1]) return null; }
      return r;
    }
    function grow(c, d, L, lidK) {
      const r = rays[c * 4 + d]; if (!r) return null; const path = [c]; let cur = c, dir = (d + 2) % 4;
      const okc = q => q >= 0 && freeCell(q) && (lidOf[q] ? lidOf[q] - 1 === lidK : lidK < 0) && r.indexOf(q) < 0 && path.indexOf(q) < 0;
      while (path.length < L) {
        let tot = 0; const opt = [];
        for (let k = 0; k < 4; k++) { const q = step(cur, k, w, h); if (!okc(q)) continue;
          let open = 0; for (let j = 0; j < 4; j++) if (okc(step(q, j, w, h))) open++;
          let wt = (k === dir ? 1 + 3 * (1 - o.curl) : .35 + 1.6 * o.curl) * (open === 0 ? 2.2 : open === 1 ? 1.8 : 1); if (path.length === 1) wt = k === dir ? 6 : .5;
          opt.push([q, k, wt]); tot += wt; }
        if (!opt.length) break; let x = R() * tot, z = opt[0]; for (const a of opt) { x -= a[2]; if (x <= 0) { z = a; break; } }
        path.push(z[0]); cur = z[0]; dir = z[1];
      }
      return path.length < 2 ? null : path;
    }
    function put(path, d, extra) {
      const i = noodles.length; noodles.push(Object.assign({ path, dir: d }, extra)); raySet.push(rays[path[0] * 4 + d]);
      for (const c of path) occ[c] = i + 1; touch(path, extra && extra.lid); recover();
    }
    function touch(path, lidK) { for (const c of path) for (let k = 0; k < 4; k++) { const q = step(c, k, w, h); if (q < 0) continue; if (topOf[q]) topShut[topOf[q] - 1] = true; if (lidOf[q] && lidOf[q] - 1 !== (lidK === undefined ? -1 : lidK)) lidShut[lidOf[q] - 1] = true; } }
    function recover() { cover.fill(0); for (let i = 0; i < noodles.length; i++) { let b = false; for (const q of raySet[i]) if (occ[q]) { b = true; break; } if (!b) for (const q of raySet[i]) cover[q]++; } }
    function selfTouch(path, d) { // a noodle may not lie next to a topping that its own ray must cross
      const r = rays[path[0] * 4 + d]; for (const c of path) for (let k = 0; k < 4; k++) { const q = step(c, k, w, h); if (q >= 0 && (topOf[q] || lidOf[q]) && r.some(z => topOf[z] === topOf[q] && topOf[q] || lidOf[z] === lidOf[q] && lidOf[q] && lidOf[c] !== lidOf[q])) return true; }
      return false;
    }
    function score(path, d) {
      let v = 0, dep = 0; const set = new Set();
      for (const c of path) { if (cover[c]) set.add(c); dep += depth[c]; }
      let blocks = 0; for (let i = 0; i < noodles.length; i++) { let was = false, now = false; for (const q of raySet[i]) { if (occ[q]) was = true; else if (path.indexOf(q) >= 0) now = true; } if (!was && now) blocks++; }
      v += blocks * o.tangle; v += dep / path.length * 1.1;
      let pocket = 0; for (const c of path) for (let k = 0; k < 4; k++) { const q = step(c, k, w, h); if (q >= 0 && freeCell(q) && path.indexOf(q) < 0) { let n = 0; for (let j = 0; j < 4; j++) { const z = step(q, j, w, h); if (z >= 0 && freeCell(z) && path.indexOf(z) < 0) n++; } if (!n) pocket++; } }
      v -= pocket * 3; v += Math.min(path.length, o.len) * .35; v += R() * .8; return v;
    }
    function best(lidK, tries, L) {
      const cells = []; for (let c = 0; c < N; c++) if (freeCell(c) && (lidK < 0 ? !lidOf[c] : lidOf[c] - 1 === lidK)) cells.push(c);
      if (!cells.length) return null; let b = null, bv = -1e9;
      for (let k = 0; k < tries; k++) { const c = cells[ri(cells.length)], d = ri(4); if (!rayClear(c, d, lidK)) continue; const p = grow(c, d, L || Math.max(2, Math.min(o.maxLen, Math.round(o.len * (.45 + R() * 1.15)))), lidK); if (!p || selfTouch(p, d)) continue; const v = score(p, d); if (v > bv) { bv = v; b = { path: p, dir: d }; } }
      if (!b) for (const c of cells) for (let d = 0; d < 4; d++) { if (!rayClear(c, d, lidK)) continue; const p = grow(c, d, 3, lidK); if (p && !selfTouch(p, d)) { const v = score(p, d); if (v > bv) { bv = v; b = { path: p, dir: d }; } } }
      return b;
    }
    for (let k = 0; k < cloches.length; k++) { let g = 0; while (g++ < 30) { const b = best(k, 12); if (!b) break; put(b.path, b.dir, { lid: k }); } }
    let ties = o.ties || 0, tieId = 0, guard = 0; const tieAt = []; for (let k = 0; k < ties; k++) tieAt.push(.15 + .7 * (k + R()) / ties);
    let filled = 0; const total = area - toppings.reduce((a, t) => a + t.cells.length, 0);
    const count = () => { let n = 0; for (let c = 0; c < N; c++) if (occ[c]) n++; return n; };
    while (guard++ < 400) {
      filled = count() / total;
      const b = best(-1, 14); if (!b) break;
      if (tieAt.length && filled >= tieAt[0]) { // try to add a tied pair: two neighbours whose ways out are both clear of each other
        tieAt.shift(); let done = false;
        for (let k = 0; k < 40 && !done; k++) {
          const a = best(-1, 5); if (!a) break; const keep = snapshot(); put(a.path, a.dir, { tie: tieId });
          const ra = raySet[raySet.length - 1];
          for (let m = 0; m < 14; m++) { const c = best(-1, 5); if (!c) break; if (c.path.some(q => ra.indexOf(q) >= 0) || !c.path.some(q => a.path.some(z => [0, 1, 2, 3].some(k => step(z, k, w, h) === q)))) continue; put(c.path, c.dir, { tie: tieId }); done = true; break; }
          if (!done) restore(keep); else tieId++;
        }
        continue;
      }
      put(b.path, b.dir);
    }
    function snapshot() { return { n: noodles.length, occ: occ.slice(), t: topShut.slice(), l: lidShut.slice() }; }
    function restore(k) { noodles.length = k.n; raySet.length = k.n; occ.set(k.occ); for (let i = 0; i < k.t.length; i++) topShut[i] = k.t[i]; for (let i = 0; i < k.l.length; i++) lidShut[i] = k.l[i]; recover(); }
    if (ties && tieId < ties) return null;
    // absorb left-over cells into tails
    let changed = true, rounds = 0;
    const lvl = () => ({ w, h, mask: rows(), noodles, toppings, cloches });
    const rows = () => { const a = []; for (let y = 0; y < h; y++) { let s = ''; for (let x = 0; x < w; x++) s += mask[y * w + x]; a.push(s); } return a; };
    while (changed && rounds++ < 6) { changed = false;
      for (let c = 0; c < N; c++) if (freeCell(c)) for (let k = 0; k < 4 && !occ[c]; k++) { const q = step(c, k, w, h); if (q < 0 || !occ[q]) continue; const n = noodles[occ[q] - 1];
        if (n.path[n.path.length - 1] !== q || n.path.length >= o.maxLen + 2 || raySet[occ[q] - 1].indexOf(c) >= 0) continue; if ((lidOf[c] || 0) !== (lidOf[q] || 0)) continue;
        n.path.push(c); if (E.solve(E.compile(lvl()))) { occ[c] = occ[q]; changed = true; } else n.path.pop(); } }
    // specials that only change labels, checked by the solver
    const plain = () => noodles.map((n, i) => i).filter(i => { const n = noodles[i]; return n.tie === undefined && n.dir2 === undefined && !n.ice && !n.hot && n.lid === undefined; });
    for (let k = 0, g = 0; k < (o.twos || 0) && g < 200; g++) { const p = plain().filter(i => noodles[i].path.length >= 4); if (!p.length) return null; const n = noodles[p[ri(p.length)]], a = n.path[n.path.length - 1], b = n.path[n.path.length - 2];
      let d = 0; for (let j = 0; j < 4; j++) if (step(b, j, w, h) === a) d = j; const r = rays[a * 4 + d]; if (!r || r.some(q => n.path.indexOf(q) >= 0)) continue; n.dir2 = d; k++; if (g > 190) return null; }
    const order = () => { const L = E.compile(lvl()), s = E.solve(L); return s; };
    if (o.ice) { const sol = order(); if (!sol) return null; const pos = {}; let cnt = 0; { const L = E.compile(lvl()); let s = E.start(L); for (const m of sol) { pos[m.i] = s.out; s = E.tap(L, s, m.i, m.end).state; } }
      let k = 0, g = 0; while (k < o.ice && g++ < 200) { const p = plain().filter(i => (pos[i] || 0) >= 3); if (!p.length) break; const n = noodles[p[ri(p.length)]], idx = noodles.indexOf(n); n.ice = Math.max(2, Math.min(o.iceMax || 20, Math.round(pos[idx] * (.35 + R() * .6)))); if (E.solve(E.compile(lvl()))) k++; else delete n.ice; }
      if (k < o.ice) return null; }
    if (o.hots) { let k = 0, g = 0; while (k < o.hots && g++ < 120) { const p = plain(); if (!p.length) break; const idx = p[ri(p.length)], n = noodles[idx]; const L = E.compile(lvl()), need = E.needs(L, E.start(L), idx).size; if (need < (o.hotMin || 3) || need > noodles.length * .7) continue; n.hot = need + (o.hotSlack === undefined ? 3 : o.hotSlack); if (n.hot >= noodles.length) { delete n.hot; continue; } if (E.solve(E.compile(lvl()))) k++; else delete n.hot; }
      if (k < o.hots) return null; }
    for (const n of noodles) delete n.lid;
    // colours: neighbours differ
    const pal = o.colors, used = new Array(noodles.length).fill(-1), tally = {};
    for (let i = 0; i < noodles.length; i++) { const bad = new Set(); for (const c of noodles[i].path) for (let k = 0; k < 4; k++) { const q = step(c, k, w, h); if (q >= 0 && occ[q] && used[occ[q] - 1] >= 0) bad.add(used[occ[q] - 1]); }
      let c = pal.filter(p => !bad.has(p)); if (!c.length) c = pal.slice(); c.sort((a, b) => (tally[a] || 0) - (tally[b] || 0)); const pick = c[ri(Math.min(3, c.length))]; used[i] = pick; tally[pick] = (tally[pick] || 0) + 1; noodles[i].color = pick; }
    // shuffle so the order in the file does not give the solution away
    for (let i = noodles.length - 1; i > 0; i--) { const j = ri(i + 1), t = noodles[i]; noodles[i] = noodles[j]; noodles[j] = t; }
    const out = { w, h, shape: o.shape, mask: rows(), noodles }; if (toppings.length) out.toppings = toppings; if (cloches.length) out.cloches = cloches;
    out.fill = count() / total; return out;
  }

  /* How hard is it to find the next free noodle? effort = sum over the solve of (noodles left / free noodles), averaged over a few orders. */
  function measure(level, seed) {
    const L = E.compile(level), R = rng(seed || 7); let eff = 0, freeSum = 0, steps = 0, layers = 0; const RUNS = 3;
    for (let k = 0; k < RUNS; k++) { let s = E.start(L, 99); while (s.status === 'play') { const f = E.freeList(L, s); if (!f.length) return null; eff += s.left / f.length; freeSum += f.length; steps++; s = E.tap(L, s, f[(R() * f.length) | 0], 0).state; } }
    { let s = E.start(L, 99); while (s.status === 'play') { layers++; for (const i of E.freeList(L, s)) if (s.alive[i]) s = E.tap(L, s, i, 0).state; if (layers > 200) return null; } }
    return { effort: eff / RUNS, avgFree: freeSum / steps, layers, startFree: E.freeList(L, E.start(L)).length };
  }

  /* Settings for a board from one number t (0 easy .. 1 very hard). Used by the Daily Bowl and the Midnight Menu. */
  function endlessSpec(t, seed, opt) {
    opt = opt || {}; const R = rng(seed ^ 0x51AB), shapes = ['round', 'soft', 'bento', 'heart', 'flower', 'cat', 'star', 'cloud', 'gourd', 'fish'];
    const w = Math.round(6 + 5.4 * t), h = Math.round(7 + 7 * t), big = w >= 9;
    const s = { w, h, seed, shape: opt.shape || shapes[(R() * (big ? shapes.length : 3)) | 0], len: 4.2 + 1.4 * t, maxLen: 10, curl: .3 + .3 * R(), tangle: 1.2 + 3 * t, colors: [0, 1, 2, 3, 4, 5, 6, 7] };
    const kinds = ['egg', 'fishcake', 'mushroom', 'prawn', 'lime', 'tomato'], k = kinds[(R() * kinds.length) | 0], q = (R() * 5) | 0;
    if (t > .15) s.toppings = [[1, 1, k], [1, 1, k]]; if (t > .35) { if (q === 0) s.ties = 2; if (q === 1) s.ice = 3; if (q === 2) s.hots = 2; if (q === 3) s.twos = 3; if (q === 4) s.toppings = [[2, 2, 'egg'], [1, 1, k], [1, 1, k]]; }
    return s;
  }
  function make(spec, tries, fillMin) { let b = null; for (let k = 0; k < (tries || 30); k++) { const q = board(Object.assign({}, spec, { seed: (spec.seed + k * 7919) >>> 0 })); if (!q || !E.solve(E.compile(q))) continue; if (!b || q.fill > b.fill) b = q; if (b.fill >= (fillMin || .95)) break; } return b; }
  function dateSeed(y, m, d) { return (y * 10000 + m * 100 + d) * 2654435761 >>> 0; }
  function daily(y, m, d) { const wd = new Date(Date.UTC(y, m - 1, d)).getUTCDay(); const t = [.75, .3, .4, .5, .55, .65, .8][wd]; const spec = endlessSpec(t, dateSeed(y, m, d)); const l = make(spec, 24, .95); l.daily = true; return l; }
  return { rng, SHAPES, makeMask, board, make, measure, endlessSpec, dateSeed, daily };
});
