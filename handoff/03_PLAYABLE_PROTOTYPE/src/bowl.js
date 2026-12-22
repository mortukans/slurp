/* The bowl: a ceramic rim that follows any board shape, the broth, and the painted bottom that shows when the bowl is empty. */
const Bowl = (function () {
  const M = Noodle.mix, RG = Noodle.rgba;
  /* rim styles. a/b = rim light and dark, band = painted band colour, edge = outline, pat = band pattern, glaze = inside of the bowl */
  const STYLES = [
    { id: 'lantern', name: 'Lantern Red', a: '#ff6a4a', b: '#c81e1a', edge: '#5b0a12', band: '#ffd76a', pat: 'dots', glaze: '#fff3dc', pal: { I: '#8f1d1d', A: '#f08a1a', S: '#f3c9a4', C: '#fff3dc' }, price: 0 },
    { id: 'nonna', name: 'Nonna Blue', a: '#fffaf0', b: '#d9c9ae', edge: '#5a4632', band: '#2d63c8', pat: 'waves', glaze: '#fffaf0', pal: { I: '#1f4aa8', A: '#e2532f', S: '#a9c4ef', C: '#fffaf0' }, price: 0 },
    { id: 'celadon', name: 'Garden Celadon', a: '#b9ecc6', b: '#5fae86', edge: '#1d4f3c', band: '#f6ffe9', pat: 'leaves', glaze: '#e9fbe6', pal: { I: '#1f6a4c', A: '#e8763a', S: '#9fd6b0', C: '#e9fbe6' }, price: 0 },
    { id: 'lagoon', name: 'Lagoon', a: '#5fe0e6', b: '#1590a8', edge: '#07404f', band: '#fff6dc', pat: 'scallop', glaze: '#fff8e6', pal: { I: '#0f6f86', A: '#ff7050', S: '#9fdfe6', C: '#fff8e6' }, price: 0 },
    { id: 'orbit', name: 'Orbit', a: '#9b7bff', b: '#4a2bb0', edge: '#1c0d52', band: '#6ff0ff', pat: 'dash', glaze: '#efe8ff', pal: { I: '#41259c', A: '#ff5aa8', S: '#c4b2ff', C: '#efe8ff' }, price: 0 },
    { id: 'royal', name: 'Royal Gold', a: '#ffe28a', b: '#d08a12', edge: '#5b3200', band: '#9c1440', pat: 'gems', glaze: '#fff6de', pal: { I: '#8c1440', A: '#d99a14', S: '#efc9a0', C: '#fff6de' }, price: 0 },
    { id: 'ink', name: 'Ink Kitchen', a: '#5a5478', b: '#262040', edge: '#0e0a1e', band: '#ffb43a', pat: 'dash', glaze: '#f4efe6', pal: { I: '#2a2446', A: '#e8542f', S: '#bdb6cf', C: '#f4efe6' }, price: 400 },
    { id: 'peach', name: 'Peach Bun', a: '#ffc9b0', b: '#f08a70', edge: '#7a2a22', band: '#fff6e6', pat: 'dots', glaze: '#fff4ea', pal: { I: '#b8433a', A: '#f2a01e', S: '#ffcdb8', C: '#fff4ea' }, price: 600 },
    { id: 'matcha', name: 'Matcha', a: '#cfe07a', b: '#7f9c26', edge: '#38480a', band: '#fffbe0', pat: 'waves', glaze: '#fbfbe0', pal: { I: '#53701a', A: '#e06a3a', S: '#ccd99a', C: '#fbfbe0' }, price: 900 },
    { id: 'copper', name: 'Copper Pot', a: '#ffb88a', b: '#b0572a', edge: '#4c1d08', band: '#ffe6c9', pat: 'rivets', glaze: '#ffeedd', pal: { I: '#8a3c16', A: '#2f9d94', S: '#eebf9d', C: '#ffeedd' }, price: 1200 },
    { id: 'snow', name: 'Snow Dish', a: '#ffffff', b: '#b8d4f2', edge: '#33527c', band: '#6fb6ff', pat: 'scallop', glaze: '#f6fbff', pal: { I: '#2b5f9e', A: '#ff6a7c', S: '#b9d9f7', C: '#f6fbff' }, price: 1600 },
    { id: 'midnight', name: 'Pass: Midnight Gold', a: '#3a2f78', b: '#140e3a', edge: '#07041c', band: '#ffcf4a', pat: 'gems', glaze: '#fff3d6', pal: { I: '#2a1f6a', A: '#e0a020', S: '#c9bfee', C: '#fff3d6' }, price: -1 }
  ];
  const BROTH = [ // one per world: light, mid, deep, oil
    ['#f0a23c', '#d47a1e', '#9a4a10', '#ffe08a'], ['#ea6a3e', '#cc4426', '#8a2416', '#ffc48a'], ['#d9c25a', '#b79a34', '#75621a', '#fff3a8'],
    ['#5cc6c2', '#2f9ca4', '#176272', '#d6fff0'], ['#8a63dc', '#5f3cb8', '#351c7c', '#e6c4ff'], ['#e07a80', '#bd4a62', '#7c2442', '#ffd6bc']];
  /* Smooth outline of the board in cell units, traced from a blurred copy of the mask. */
  function outline(level) {
    if (level.shape === 'round') { // a real ellipse, just big enough for every cell
      const a = level.w / 2, b = level.h / 2; let k = 0, sh = .24;
      for (let y = 0; y < level.h; y++) for (let x = 0; x < level.w; x++) if (level.mask[y][x] === '1') { const dx = Math.max(0, Math.abs(x + .5 - a) + .5 - sh), dy = Math.max(0, Math.abs(y + .5 - b) + .5 - sh); k = Math.max(k, Math.hypot(dx / a, dy / b)); }
      const n = Math.round((a + b) * 3.14 * k / .16), Q = []; for (let i = 0; i < n; i++) { const t = i / n * Math.PI * 2; Q.push([a + a * k * Math.cos(t), b + b * k * Math.sin(t)]); }
      return { pts: Q, step: .16 };
    }
    const R = 5, pad = 2, W = (level.w + 2 * pad) * R + 1, H = (level.h + 2 * pad) * R + 1; let f = new Float32Array(W * H);
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const cx = Math.floor((x / R) - pad), cy = Math.floor((y / R) - pad); f[y * W + x] = cx >= 0 && cy >= 0 && cx < level.w && cy < level.h && level.mask[cy][cx] === '1' ? 1 : 0; }
    const m = Math.min(level.w, level.h), r = m > 10 ? 4 : m > 7 ? 3 : 2;
    for (let k = 0; k < 3; k++) for (const [sx, sy] of [[1, 0], [0, 1]]) { const g = new Float32Array(W * H); for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { let s = 0; for (let j = -r; j <= r; j++) { const X = x + sx * j, Y = y + sy * j; if (X >= 0 && Y >= 0 && X < W && Y < H) s += f[Y * W + X]; } g[y * W + x] = s / (2 * r + 1); } f = g; }
    const T = r > 3 ? .33 : .36, seg = new Map(), key = (a, b) => a + '_' + b, V = (x, y) => f[y * W + x];
    // marching squares, always keeping the inside on the same hand so the pieces chain up
    const hE = (x, y) => [x + (T - V(x, y)) / (V(x + 1, y) - V(x, y)), y, key('h' + x, y)], vE = (x, y) => [x, y + (T - V(x, y)) / (V(x, y + 1) - V(x, y)), key('v' + x, y)];
    for (let y = 0; y < H - 1; y++) for (let x = 0; x < W - 1; x++) {
      const a = V(x, y) > T, b = V(x + 1, y) > T, c = V(x + 1, y + 1) > T, d = V(x, y + 1) > T, n = a | b << 1 | c << 2 | d << 3; if (!n || n === 15) continue;
      const t = () => hE(x, y), rr = () => vE(x + 1, y), bt = () => hE(x, y + 1), l = () => vE(x, y), add = (p, q) => seg.set(p[2], [p, q]);
      switch (n) { case 1: add(l(), t()); break; case 2: add(t(), rr()); break; case 3: add(l(), rr()); break; case 4: add(rr(), bt()); break; case 5: add(l(), t()); add(rr(), bt()); break; case 6: add(t(), bt()); break; case 7: add(l(), bt()); break; case 8: add(bt(), l()); break; case 9: add(bt(), t()); break; case 10: add(t(), rr()); add(bt(), l()); break; case 11: add(bt(), rr()); break; case 12: add(rr(), l()); break; case 13: add(rr(), t()); break; case 14: add(t(), l()); break; }
    }
    let best = []; while (seg.size) { const [k0, s0] = seg.entries().next().value; const loop = []; let k = k0; while (seg.has(k)) { const s = seg.get(k); seg.delete(k); loop.push([s[0][0] / R - pad, s[0][1] / R - pad]); k = s[1][2]; } if (loop.length > best.length) best = loop; }
    // even spacing + two smoothing passes
    let P = best, len = 0; for (let i = 0; i < P.length; i++) { const q = P[(i + 1) % P.length]; len += Math.hypot(q[0] - P[i][0], q[1] - P[i][1]); }
    const n = Math.max(80, Math.round(len / .16)), st = len / n, Q = []; let i = 0, a = P[0], b = P[1 % P.length], d = Math.hypot(b[0] - a[0], b[1] - a[1]), pos = 0;
    for (let k = 0; k < n; k++) { while (pos > d) { pos -= d; i++; a = P[i % P.length]; b = P[(i + 1) % P.length]; d = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1e-6; } Q.push([a[0] + (b[0] - a[0]) * pos / d, a[1] + (b[1] - a[1]) * pos / d]); pos += st; }
    for (let k = 0; k < 4; k++) { const Z = Q.map((q, j) => { const u = Q[(j + n - 1) % n], v = Q[(j + 1) % n]; return [q[0] * .5 + (u[0] + v[0]) * .25, q[1] * .5 + (u[1] + v[1]) * .25]; }); for (let j = 0; j < n; j++) Q[j] = Z[j]; }
    return { pts: Q, step: st };
  }
  function offset(O, r) { const Q = O.pts, n = Q.length; return Q.map((q, i) => { const a = Q[(i + n - 2) % n], b = Q[(i + 2) % n], dx = b[0] - a[0], dy = b[1] - a[1], d = Math.hypot(dx, dy) || 1; return [q[0] + dy / d * r, q[1] - dx / d * r]; }); }
  function path(P) { const p = new Path2D(); P.forEach((q, i) => i ? p.lineTo(q[0], q[1]) : p.moveTo(q[0], q[1])); p.closePath(); return p; }
  function ok(O) { let s = 0; const Q = O.pts; for (let i = 0; i < Q.length; i++) { const a = Q[i], b = Q[(i + 1) % Q.length]; s += a[0] * b[1] - b[0] * a[1]; } return s > 0; }
  /* Build both faces of the bowl. cell = pixels per cell, rim = rim width in cells. Returns {full, empty, pad} canvases drawn at (-pad,-pad) cells. */
  function build(level, cell, rim, style, world, picture, mk) {
    const O = outline(level); if (!ok(O)) O.pts.reverse();
    const pad = rim * 1.0 + 1.1, w = Math.ceil((level.w + 2 * pad) * cell), h = Math.ceil((level.h + 2 * pad) * cell), S = STYLES[style], B = BROTH[world - 1] || BROTH[0];
    const inn = path(offset(O, .13)), rimP = path(offset(O, rim + .13)), midPts = offset(O, rim * .52 + .13), lip = path(offset(O, .13 + rim * .16));
    const mkc = mk || ((a, b) => { const c = document.createElement('canvas'); c.width = a; c.height = b; return c; });
    function paint(empty) {
      const cv = mkc(w, h), c = cv.getContext('2d'); c.scale(cell, cell); c.translate(pad, pad); const W = level.w, H = level.h;
      // shadow on the table
      for (let k = 0; k < 7; k++) { c.save(); c.translate(.10 * k * rim, (.28 + .15 * k) * rim); c.fillStyle = 'rgba(20,5,18,.085)'; c.fill(rimP); c.restore(); }
      // thickness of the bowl under the rim
      c.save(); c.translate(0, rim * .42); c.fillStyle = S.edge; c.fill(rimP); c.restore(); c.save(); c.translate(0, rim * .30); c.fillStyle = M(S.b, S.edge, .45); c.fill(rimP); c.restore();
      // rim
      c.fillStyle = S.edge; c.fill(rimP); c.lineJoin = 'round'; c.lineWidth = rim * .14; c.strokeStyle = S.edge; c.stroke(rimP);
      let g = c.createLinearGradient(0, -rim, W * .5, H + rim); g.addColorStop(0, M(S.a, '#ffffff', .35)); g.addColorStop(.35, S.a); g.addColorStop(1, S.b); const r1 = path(offset(O, rim * .94 + .13)); c.fillStyle = g; c.fill(r1);
      // painted band
      band(c, midPts, rim, S);
      // glaze shine: bright arc at the top left, dark at the bottom right, clipped to the rim
      c.save(); c.clip(r1); c.lineWidth = rim * .34; c.strokeStyle = 'rgba(255,255,255,.42)'; c.save(); c.translate(rim * .12, rim * .20); c.stroke(r1); c.restore(); c.strokeStyle = RG(S.edge, .30); c.save(); c.translate(-rim * .10, -rim * .16); c.stroke(r1); c.restore(); c.restore();
      const n = midPts.length, hi = path(offset(O, rim * .78 + .13)); void hi; c.lineCap = 'round'; c.strokeStyle = 'rgba(255,255,255,.95)'; const pp = offset(O, rim * .70 + .13);
      let k0 = 0, bv = 1e9; pp.forEach((q, i) => { const v = q[0] * .9 + q[1]; if (v < bv) { bv = v; k0 = i; } });
      for (const [a, b, lw] of [[-.055, .035, .17], [.05, .065, .17], [-.085, -.07, .13]]) { c.lineWidth = rim * lw; c.beginPath(); for (let j = Math.round(a * n); j <= Math.round(b * n); j++) { const q = pp[(k0 + j + n) % n]; c.lineTo(q[0], q[1]); } c.stroke(); }
      // inner lip
      c.fillStyle = M(S.b, S.edge, .55); c.fill(lip); c.fillStyle = empty ? M(S.glaze, S.b, .35) : B[2]; c.fill(inn);
      // the inside
      c.save(); c.clip(inn);
      const R = Math.max(W, H) * .62; g = c.createRadialGradient(W * .46, H * .42, R * .05, W * .5, H * .5, R * 1.12);
      if (empty) { g.addColorStop(0, M(S.glaze, '#ffffff', .5)); g.addColorStop(.62, S.glaze); g.addColorStop(1, M(S.glaze, S.b, .38)); }
      else { g.addColorStop(0, B[0]); g.addColorStop(.6, B[1]); g.addColorStop(1, B[2]); }
      c.fillStyle = g; c.fillRect(-2, -2, W + 4, H + 4);
      if (empty) {
        c.lineWidth = .10; c.strokeStyle = RG(S.pal.I, .55); c.stroke(path(offset(O, -.32))); c.lineWidth = .045; c.stroke(path(offset(O, -.52)));
        const s = Math.min(W, H) * .74; Pictures.draw(c, picture, W / 2, H / 2 + (level.shape === 'heart' ? -H * .05 : level.shape === 'crown' ? H * .14 : level.shape === 'gourd' ? H * .1 : 0), s * (level.shape === 'star' ? .72 : level.shape === 'gourd' ? .85 : 1), S.pal);
      } else {
        // the broth: light swirls, oil circles, spring onion rings
        const rd = (i => { const v = Math.sin(i * 91.7 + level.id * 7.3 + W) * 43758.5; return v - Math.floor(v); }); c.lineCap = 'round';
        for (let i = 0; i < Math.round(W * H * .10) + 3; i++) { const x = rd(i + 40) * W, y = rd(i + 140) * H, r = .5 + rd(i + 240) * 1.1, a = rd(i + 340) * 6; c.strokeStyle = RG(B[3], .22); c.lineWidth = .06 + rd(i + 440) * .10; c.beginPath(); c.arc(x, y, r, a, a + 1.1 + rd(i + 540)); c.stroke(); }
        const oil = (x, y, r) => { const q = c.createRadialGradient(x - r * .3, y - r * .3, r * .1, x, y, r); q.addColorStop(0, RG(B[3], .16)); q.addColorStop(.8, RG(B[3], .34)); q.addColorStop(1, RG(B[3], .10)); c.fillStyle = q; c.beginPath(); c.arc(x, y, r, 0, 7); c.fill(); c.lineWidth = .03; c.strokeStyle = RG(B[3], .85); c.stroke(); c.strokeStyle = 'rgba(255,255,255,.85)'; c.lineWidth = r * .16; c.beginPath(); c.arc(x, y, r * .66, 3.5, 4.5); c.stroke(); };
        for (let i = 0; i < Math.round(W * H * .34); i++) oil(rd(i) * W, rd(i + 500) * H, .06 + rd(i + 900) ** 2 * .30);
        for (let i = 0; i < Math.round(W * H * .13) + 2; i++) { const x = rd(i + 1300) * W, y = rd(i + 1500) * H, r = .15 + rd(i + 1700) * .07; c.save(); c.translate(x, y); c.rotate(rd(i) * 3); c.scale(1, .82); c.strokeStyle = 'rgba(60,20,4,.30)'; c.lineWidth = r * .62; c.beginPath(); c.arc(.03, .06, r, 0, 7); c.stroke(); for (const [col, w] of [['#3f7d14', .66], ['#7cc03a', .48], ['#d6f2a0', .16]]) { c.strokeStyle = col; c.lineWidth = r * w; c.beginPath(); c.arc(0, 0, r, 0, 7); c.stroke(); } c.restore(); }
      }
      // shade thrown by the rim into the bowl, light on the far side
      c.lineJoin = 'round'; for (let k = 0; k < 5; k++) { c.save(); c.translate(.05 * k, .10 * k); c.lineWidth = .24 + .20 * k; c.strokeStyle = empty ? RG(S.edge, .07) : 'rgba(50,8,6,.11)'; c.stroke(inn); c.restore(); }
      c.save(); c.translate(-.05, -.07); c.lineWidth = .10; c.strokeStyle = empty ? 'rgba(255,255,255,.8)' : RG(B[3], .35); c.stroke(inn); c.restore();
      c.restore(); return cv;
    }
    return { full: paint(false), empty: paint(true), pad, inner: inn, rim, outline: O, rimPts: offset(O, rim + .13) };
  }
  function band(c, P, rim, S) {
    const n = P.length; let L = 0; const cum = [0]; for (let i = 0; i < n; i++) { const q = P[(i + 1) % n]; L += Math.hypot(q[0] - P[i][0], q[1] - P[i][1]); cum.push(L); }
    const at = s => { s = (s % L + L) % L; let i = Math.min(n - 1, Math.floor(s / L * n)); while (cum[i] > s) i--; while (cum[i + 1] < s) i++; const t = (s - cum[i]) / (cum[i + 1] - cum[i] || 1), a = P[i], b = P[(i + 1) % n], d = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1; return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, (b[0] - a[0]) / d, (b[1] - a[1]) / d]; };
    c.save(); c.strokeStyle = c.fillStyle = S.band; c.lineCap = 'round'; c.lineJoin = 'round';
    const every = (gap, f) => { const k = Math.max(8, Math.round(L / gap)); for (let i = 0; i < k; i++) { const q = at(i * L / k); c.save(); c.translate(q[0], q[1]); c.rotate(Math.atan2(q[3], q[2])); f(i, L / k); c.restore(); } };
    if (S.pat === 'dots') { every(rim * .95, i => { c.beginPath(); c.arc(0, 0, rim * (i & 1 ? .12 : .20), 0, 7); c.fill(); }); }
    else if (S.pat === 'dash') { c.lineWidth = rim * .16; every(rim * 1.5, (i, g) => { c.beginPath(); c.moveTo(-g * .26, 0); c.lineTo(g * .26, 0); c.stroke(); c.beginPath(); c.arc(g / 2, 0, rim * .10, 0, 7); c.fill(); }); }
    else if (S.pat === 'waves') { c.lineWidth = rim * .15; const a = rim * .17, k = Math.round(L / (rim * 1.5)); c.beginPath(); const N = k * 14; for (let i = 0; i <= N; i++) { const q = at(i * L / N), v = Math.sin(i / 14 * 6.2832) * a; c.lineTo(q[0] - q[3] * v, q[1] + q[2] * v); } c.closePath(); c.stroke(); }
    else if (S.pat === 'leaves') { every(rim * 1.15, i => { c.rotate(i & 1 ? .5 : -.5); c.beginPath(); c.ellipse(0, 0, rim * .36, rim * .14, 0, 0, 7); c.fill(); }); }
    else if (S.pat === 'scallop') { c.lineWidth = rim * .13; every(rim * 1.05, (i, g) => { c.beginPath(); c.arc(0, -rim * .22, g * .42, .15, 2.99); c.stroke(); }); }
    else if (S.pat === 'gems') { every(rim * 1.35, i => { c.beginPath(); if (i & 1) c.arc(0, 0, rim * .11, 0, 7); else { const r = rim * .24; c.moveTo(-r, 0); c.lineTo(0, -r); c.lineTo(r, 0); c.lineTo(0, r); c.closePath(); } c.fill(); }); }
    else if (S.pat === 'rivets') { every(rim * 1.4, () => { c.beginPath(); c.arc(0, 0, rim * .18, 0, 7); c.fill(); c.fillStyle = 'rgba(80,30,10,.35)'; c.beginPath(); c.arc(rim * .03, rim * .05, rim * .10, 0, 7); c.fill(); c.fillStyle = S.band; }); }
    c.restore();
  }
  function bounds(level) { const O = outline(level); let a = 9e9, b = 9e9, c = -9e9, d = -9e9; for (const q of O.pts) { a = Math.min(a, q[0]); b = Math.min(b, q[1]); c = Math.max(c, q[0]); d = Math.max(d, q[1]); } return { x0: a, y0: b, x1: c, y1: d }; }
  return { STYLES, BROTH, outline, build, bounds };
})();
