/* The play screen: board drawing, input, all motion. Rules live in engine.js, this file only shows what happened. */
const Play = (function () {
  const E = SlurpEngine, N = Noodle, HX = [0, 1, 0, -1], HY = [-1, 0, 1, 0], PI = Math.PI;
  let cv, c, bgc, W = 390, H = 844, K = 2, S = null;              // S = everything about the running board
  let spr = {}, cb = {}, now = 0, freeze = false, running = false, opt = { guide: true, motion: true, haptics: true };
  const clamp = (v, a, b) => v < a ? a : v > b ? b : v, lerp = (a, b, t) => a + (b - a) * t;
  const outBack = (t, s) => { s = s === undefined ? 1.70158 : s; t -= 1; return t * t * ((s + 1) * t + s) + 1; }, outCubic = t => 1 - Math.pow(1 - t, 3), inQuad = t => t * t, inOut = t => t < .5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2;
  /* all times in ms, copied to tokens.json */
  const T = { press: 90, antic: 70, slurpMin: 420, slurpMax: 660, lunge: 95, lungePerCell: 26, lungeBack: 260, pop: 560, lift: 620, intro: 620, drain: 850, gulp: 260, combo: 1600 };

  function init(canvas, bgCanvas, sprites, callbacks) {
    cv = canvas; bgc = bgCanvas; c = cv.getContext('2d'); spr = sprites; cb = callbacks;
    cv.addEventListener('pointerdown', down); cv.addEventListener('pointermove', move); window.addEventListener('pointerup', up);
    window.addEventListener('pointercancel', () => { ptr.clear(); if (S) S.press = null; });
    cv.addEventListener('wheel', e => { if (!S) return; e.preventDefault(); zoomAt(e.offsetX, e.offsetY, S.view.z * (e.deltaY < 0 ? 1.12 : .89)); }, { passive: false });
  }
  function safe() { return { t: H >= 900 ? 59 : H >= 800 ? 47 : 20, b: H >= 800 ? 34 : 0 }; }
  function layout() {
    const s = safe(), small = H < 740, udoH = small ? 104 : H > 900 ? 172 : 150, edge = s.t + (small ? 92 : H > 900 ? 158 : 138), banner = 50 + s.b, boost = H - banner - (small ? 66 : 76);
    return { s, small, udoH, edge, boardTop: edge + (small ? 11 : 15), boardBot: boost - (small ? 4 : 8), boost, bannerTop: H - banner, udoX: W / 2, udoY: edge + udoH * .10 };
  }
  function resize(w, h, k) { W = w; H = h; K = k; for (const x of [cv, bgc]) { x.width = Math.round(W * K); x.height = Math.round(H * K); x.style.width = W + 'px'; x.style.height = H + 'px'; } heads.clear(); if (S) { place(); bake(); paintBg(); } }

  /* ---------- start a board ---------- */
  function start(level, o) {
    o = o || {}; const L = E.compile(level);
    S = { L, level, o, st: E.start(L, o.hearts === undefined ? E.MAX_HEARTS : o.hearts), t0: now, world: level.world || o.world || 1, movers: [], lunges: [], parts: [], texts: [], live: new Set(), moods: {}, combo: 0, comboT: -9e9, lastTap: now, mode: null, peekT: -1, hint: null, drain: -1, view: { z: 1, x: 0, y: 0 }, udo: { mood: 'idle', until: 0, sqT: -9e9 }, look: null, introDone: false, topT: {}, lidT: {}, ripple: [], nextRipple: now + 900, shake: -9e9, press: null };
    N.env.broth = Bowl.BROTH[S.world - 1][3]; S.style = o.style !== undefined ? o.style : S.world - 1; place(); prepare(); paintBg();
    if (freeze || o.noIntro) { S.introDone = true; S.t0 = now - 5000; } bake(); running = true; openAt = performance.now(); return S;
  }
  function stop() { running = false; S = null; c.setTransform(1, 0, 0, 1, 0, 0); c.clearRect(0, 0, cv.width, cv.height); }
  /* a hat makes Udo taller: scale him so nothing goes under the Dynamic Island */
  const hatTop = {}; function fitHat(G) {
    const im = spr[S.o.hat]; if (!im) return G; let f = hatTop[S.o.hat]; if (f === undefined) { const q = document.createElement('canvas'); q.width = 32; q.height = 44; const x = q.getContext('2d'); x.drawImage(im, 0, 0, 32, 44); const d = x.getImageData(0, 0, 32, 44).data; f = 0; for (let i = 3; i < d.length; i += 4) if (d[i] > 40) { f = ((i / 4 / 32) | 0) / 44; break; } hatTop[S.o.hat] = f; }
    G.udoH = Math.min(G.udoH, (G.edge + G.udoH * .10 - G.s.t + 1) / (704 / 512 * (1 - f))); G.udoY = G.edge + G.udoH * .10; return G;
  }
  function place() {
    const l = S.level, G = S.lay = fitHat(layout()), B = Bowl.bounds(l), rim = G.small ? 11.5 : 13.5, bw = B.x1 - B.x0, bh = B.y1 - B.y0, aw = W - 14 - rim * 2, ah = G.boardBot - G.boardTop - rim * 2.5;
    const cell = Math.min(aw / bw, ah / bh, 66); S.cell = cell; S.rim = rim / cell; S.ox = W / 2 - (B.x0 + bw / 2) * cell; S.oy = G.boardTop + rim + (ah - bh * cell) / 2 - B.y0 * cell; S.bb = B;
    S.bowl = Bowl.build(l, cell * K, S.rim, S.style, S.world, l.picture || 0); S.still = null;
    S.mouth = [(G.udoX - S.ox) / cell, (G.udoY - G.udoH + G.udoH * .63 - S.oy) / cell];
  }
  function prepare() {
    const l = S.level;
    S.n = l.noodles.map((n, i) => {
      const p = n.path.map(k => [k % l.w + .5, ((k / l.w) | 0) + .5]).reverse();     // tail .. head
      const e = p[p.length - 1]; p.push([e[0] + HX[n.dir] * .13, e[1] + HY[n.dir] * .13]);                       // the end leans towards the way out
      if (n.dir2 === undefined) { const a = p[0], b = p[1]; a[0] += (a[0] - b[0]) * .10; a[1] += (a[1] - b[1]) * .10; } else p.unshift([p[0][0] + HX[n.dir2] * .13, p[0][1] + HY[n.dir2] * .13]);
      const tr = N.track(p), P = N.pose(tr, 0, tr.len, { seed: i * 2.4, taperTail: n.dir2 === undefined }); P.nocut = n.dir2 !== undefined;
      return { pts: p, tr, P, seed: i * 2.4, dir: n.dir, dir2: n.dir2, two: n.dir2 !== undefined, mid: N.at(tr, tr.len * .5), bl: 1500 + ((i * 7919) % 4200), rnd: ((i * 37) % 100) / 100 };
    });
    S.ties = [];   // where the chive knot sits: a shared cell edge, away from the heads
    for (let i = 0; i < S.L.n; i++) {
      const j = S.L.partner[i]; if (j <= i) continue; let b = null;
      for (const a of l.noodles[i].path) for (const z of l.noodles[j].path) {
        const dx = z % l.w - a % l.w, dy = ((z / l.w) | 0) - ((a / l.w) | 0); if (Math.abs(dx) + Math.abs(dy) !== 1) continue;
        const isHead = a === l.noodles[i].path[0] || z === l.noodles[j].path[0] ? 1 : 0, v = [isHead, a % l.w + .5 + dx / 2, ((a / l.w) | 0) + .5 + dy / 2, Math.atan2(dy, dx)]; if (!b || v[0] < b[0]) b = v;
      }
      if (b) S.ties.push({ i, j, x: b[1], y: b[2], a: b[3] });
    }
  }
  function paintBg() {
    const b = bgc.getContext('2d'), G = S.lay; b.setTransform(K, 0, 0, K, 0, 0); Scenes.play(b, S.world, W, H, G.edge, spr, Math.min(K, 2));
    const sd = Scenes.SIDE[S.world], sh = 64; if (G.small) return;
    [[0, W * .19], [1, W * .81]].forEach(([k, x]) => { if (!sd[k]) return; Scenes.shade(b, x, G.edge - 3, sh * .42, 6, .55); Scenes.spr(b, spr, sd[k], x, G.edge - sh * .42, sh, 0); });
  }

  /* ---------- drawing pieces ---------- */
  const iceD = {}, HOT = { name: 'pepper', edge: '#6b0808', dark: '#c4170c', mid: '#f7391a', light: '#ffb03a', pat: 'fleck', ink: '#ffe27a', eye: '#4a0505' };
  function iceDough(ci) { return iceD[ci] || (iceD[ci] = (d => Object.assign({}, d, { name: 'ice', edge: N.mix(d.edge, '#2f6f9e', .55), dark: N.mix(d.dark, '#4fa8ea', .68), mid: N.mix(d.mid, '#8fd4ff', .74), light: N.mix(d.light, '#eefaff', .8), ink: N.mix(d.ink, '#cfeeff', .6), eye: '#1f4f7a' }))(N.DOUGH[ci])); }
  function doughOf(i) { const n = S.level.noodles[i]; if (E.frozen(S.L, S.st, i)) return iceDough(n.color); if (n.hot && !S.st.cool[i]) return HOT; return null; }
  const heads = new Map();
  function headImg(ci, mood, dir, dough, look) {
    const px = Math.round(S.cell * .53 * K * 2.7), k = [ci, mood, dir, dough ? dough.name : '', look, px].join(); let h = heads.get(k); if (h) return h; if (heads.size > 900) heads.clear();
    h = document.createElement('canvas'); h.width = h.height = px; const x = h.getContext('2d'); x.translate(px / 2, px / 2); x.scale(S.cell * K, S.cell * K);
    N.head(x, 0, 0, HX[dir], HY[dir], ci, { mood, dough, look: [look] }); heads.set(k, h); return h;
  }
  function stamp(x, i, x0, y0, dir, mood, scale, look) { const im = headImg(S.level.noodles[i].color, mood, dir, doughOf(i), look || 0), s = im.width / (S.cell * K) * (scale || 1); x.drawImage(im, x0 - s / 2, y0 - s / 2, s, s); }
  function iceShell(x, P) {
    x.fillStyle = 'rgba(170,228,255,.36)'; N.strip(x, P, 1.12, 0, 0, .02);
    N.along(x, P, -1.10, .05, 'rgba(255,255,255,.95)', 0, 0, 0, P.n); N.along(x, P, 1.10, .05, 'rgba(120,200,240,.9)', 0, 0, 0, P.n);
    x.lineWidth = .045; x.strokeStyle = 'rgba(255,255,255,.85)';
    for (let k = 6; k < P.n - 4; k += 11) { const s = k & 1 ? 1 : -1, a = P.hw[k]; x.beginPath(); x.moveTo(P.x[k] + P.nx[k] * a * s, P.y[k] + P.ny[k] * a * s); x.lineTo(P.x[k + 2] + P.nx[k] * a * s * .35, P.y[k + 2] + P.ny[k] * a * s * .35); x.lineTo(P.x[k - 1] - P.nx[k] * a * s * .1, P.y[k - 1] - P.ny[k] * a * s * .1); x.stroke(); }
  }
  function drawBody(x, i, P) {
    const d = doughOf(i);
    if (d === HOT) { x.fillStyle = 'rgba(255,150,30,.32)'; N.strip(x, P, 1, 0, 0, .12); x.fillStyle = 'rgba(255,220,90,.32)'; N.strip(x, P, 1, 0, 0, .05); }
    N.body(x, P, S.level.noodles[i].color, { dough: d, nocut: P.nocut }); if (d && d !== HOT) iceShell(x, P);
  }
  function tieOn(t) { return S.st.alive[t.i] && S.st.alive[t.j] && !S.st.loose[t.i] && !S.st.loose[t.j]; }
  function bake() { // everything that stands still goes into one picture
    const b = S.bowl; if (!S.still) { S.still = document.createElement('canvas'); S.still.width = b.full.width; S.still.height = b.full.height; }
    const x = S.still.getContext('2d'); x.setTransform(1, 0, 0, 1, 0, 0); x.clearRect(0, 0, S.still.width, S.still.height); x.scale(S.cell * K, S.cell * K); x.translate(b.pad, b.pad); S.dirty = false; if (!S.introDone) return;
    const vis = []; for (let i = 0; i < S.L.n; i++) if (S.st.alive[i] && !S.live.has(i) && !E.covered(S.L, S.st, i)) vis.push(i);
    for (const i of vis) { const q = layer(i); x.drawImage(q.sh, q.x, q.y, q.w, q.h); }
    for (const i of vis) { const q = layer(i); x.drawImage(q.im, q.x, q.y, q.w, q.h); }
    for (const t of S.ties) if (tieOn(t) && !S.live.has(t.i) && !S.live.has(t.j)) knot(x, t);
  }
  /* each resting noodle is painted once into its own small picture and only again when it thaws or cools */
  function layer(i) {
    const n = S.n[i], d = doughOf(i), key = (d ? d.name : 'plain') + S.cell * K; if (n.lay && n.lay.key === key) return n.lay; const P = n.P, m = .75, x0 = Math.min(...P.x) - m, y0 = Math.min(...P.y) - m, w = Math.max(...P.x) + m - x0, h = Math.max(...P.y) + m - y0, z = S.cell * K;
    const mk = f => { const cv = document.createElement('canvas'); cv.width = Math.ceil(w * z); cv.height = Math.ceil(h * z); const x = cv.getContext('2d'); x.scale(z, z); x.translate(-x0, -y0); f(x); return cv; };
    return n.lay = { key, x: x0, y: y0, w: Math.ceil(w * z) / z, h: Math.ceil(h * z) / z, sh: mk(x => N.shadow(x, P, .40)), im: mk(x => drawBody(x, i, P)) };
  }
  function knot(x, t) { // chive ribbon round both noodles
    x.save(); x.translate(t.x, t.y); x.rotate(t.a); x.lineCap = 'round';
    for (const [col, w, o] of [['#1d4a10', .30, 0], ['#4fa52c', .22, 0], ['#a5e36a', .07, -.05]]) { x.strokeStyle = col; x.lineWidth = w; x.beginPath(); x.moveTo(-.86, o); x.quadraticCurveTo(0, -.10 + o, .86, o); x.stroke(); }
    for (const s of [-1, 1]) for (const [col, w] of [['#1d4a10', .19], ['#6cc93a', .11]]) { x.strokeStyle = col; x.lineWidth = w; x.beginPath(); x.moveTo(0, 0); x.bezierCurveTo(.05 * s, .42 * s, .42, .52 * s, .30, .18 * s); x.quadraticCurveTo(.18, .02 * s, 0, 0); x.stroke(); }
    for (const [col, r, o] of [['#1d4a10', .19, 0], ['#86dc4a', .135, -.02], ['rgba(255,255,255,.75)', .04, -.06]]) { x.fillStyle = col; x.beginPath(); x.arc(o, o, r, 0, 7); x.fill(); } x.restore();
  }
  function badge(x, bx, by, txt, kind, s) {
    x.save(); x.translate(bx, by); x.scale(s, s); const r = .40, col = kind === 'ice' ? ['#1b5f93', '#5fbdf0', '#d9f4ff'] : ['#7a1206', '#ff7a1a', '#ffe08a'], dot = (f, R, ox, oy) => { x.fillStyle = f; x.beginPath(); x.arc(ox, oy, R, 0, 7); x.fill(); };
    dot('rgba(20,4,20,.35)', r + .03, .03, .07);
    if (kind === 'ice') { for (const [cc, lw] of [[col[0], .13], ['#fff', .06]]) { x.strokeStyle = cc; x.lineWidth = lw; x.lineCap = 'round'; for (let k = 0; k < 6; k++) { const a = k * PI / 3 + PI / 6; x.beginPath(); x.moveTo(Math.cos(a) * r, Math.sin(a) * r); x.lineTo(Math.cos(a) * (r + .15), Math.sin(a) * (r + .15)); x.stroke(); } } }
    dot(col[0], r + .03, 0, 0); dot(col[1], r - .03, 0, 0); dot(col[2], r - .10, -.03, -.04);
    if (kind === 'hot') { for (const [cc, k] of [['#7a1206', 1.25], ['#ff5a1a', 1], ['#ffd24a', .5]]) { x.fillStyle = cc; x.save(); x.translate(0, -r - .06); x.scale(k, k); x.beginPath(); x.moveTo(0, -.28); x.bezierCurveTo(.26, -.02, .20, .14, 0, .14); x.bezierCurveTo(-.20, .14, -.22, -.04, 0, -.28); x.fill(); x.restore(); } }
    x.fillStyle = kind === 'ice' ? '#0d3f68' : '#6b0f04'; x.font = '700 .52px DynaPuff'; x.textAlign = 'center'; x.textBaseline = 'middle'; x.fillText(txt, 0, .03); x.restore();
  }

  /* ---------- the frame ---------- */
  function frame(t) {
    if (!running || !S) return; const dt = clamp((t - now) / 1000, 0, .05); now = t; const s = S, G = s.lay, L = s.L, st = s.st, cell = s.cell;
    if (!s.introDone && now - s.t0 > T.intro + 260) { s.introDone = true; s.dirty = true; }
    step(); if (S !== s) return; if (s.dirty) bake();
    c.setTransform(K, 0, 0, K, 0, 0); c.clearRect(0, 0, W, H);
    const sh = now - s.shake, sx = sh < 260 && opt.motion ? Math.sin(sh * .09) * 4.5 * (1 - sh / 260) : 0;
    drawUdo(G);
    c.save(); c.translate(sx, 0); const v = s.view; if (v.z !== 1) { c.translate(v.x, v.y); c.scale(v.z, v.z); }
    if (!s.introDone) { const it = clamp((now - s.t0) / 420, 0, 1), bs = .86 + .14 * outBack(it, 2.2), Y = (G.boardTop + G.boardBot) / 2; c.translate(W / 2, Y); c.scale(bs, bs); c.translate(-W / 2, -Y); c.globalAlpha = Math.min(1, it * 3); }
    c.translate(s.ox, s.oy); c.scale(cell, cell); const b = s.bowl, bw = b.full.width / (cell * K), bh = b.full.height / (cell * K);
    c.drawImage(b.full, -b.pad, -b.pad, bw, bh); if (s.drain >= 0) drain(b, bw, bh); c.globalAlpha = 1;
    if (s.introDone) c.drawImage(s.still, -b.pad, -b.pad, bw, bh); else intro();
    if (s.peekT > now) for (let i = 0; i < L.n; i++) if (st.alive[i] && !s.live.has(i) && !E.covered(L, st, i)) for (let e = 0; e < L.rays[i].length; e++) guide(i, e, true);
    if (s.press && opt.guide && st.alive[s.press.i] && !E.frozen(L, st, s.press.i) && !E.covered(L, st, s.press.i)) for (let e = 0; e < L.rays[s.press.i].length; e++) guide(s.press.i, e, false);
    for (const r of s.ripple) if (st.alive[r.i] && !s.live.has(r.i)) { const n = s.n[r.i], u = (now - r.t) / 900; if (u < 1) { const P = N.pose(n.tr, 0, n.tr.len, { seed: n.seed, taperTail: !n.two, bulge: [{ s: lerp(-.4, n.tr.len + .4, u), amp: .15, r: .55 }] }); P.nocut = n.two; drawBody(c, r.i, P); for (const t of s.ties) if ((t.i === r.i || t.j === r.i) && tieOn(t)) knot(c, t); } }
    if (s.press && st.alive[s.press.i] && !s.live.has(s.press.i) && !E.covered(L, st, s.press.i)) {
      const list = [s.press.i], j = E.partnerOf(L, st, s.press.i), q = clamp((now - s.press.t) / T.press, 0, 1); if (j >= 0) list.push(j);
      for (const i of list) { const n = s.n[i], P = N.pose(n.tr, 0, n.tr.len, { seed: n.seed, taperTail: !n.two, thin: 1 + .13 * outBack(q) }); P.nocut = n.two; c.fillStyle = 'rgba(255,255,255,.95)'; N.strip(c, P, 1, 0, 0, .07); drawBody(c, i, P); }
      for (const t of s.ties) if (list.indexOf(t.i) >= 0 && tieOn(t)) knot(c, t);
    }
    if (s.hint && st.alive[s.hint.i] && !s.live.has(s.hint.i)) { const q = .5 + .5 * Math.sin(now / 170), P = s.n[s.hint.i].P; c.fillStyle = `rgba(255,255,190,${.45 + .4 * q})`; N.strip(c, P, 1, 0, 0, .09 + .07 * q); drawBody(c, s.hint.i, P); guide(s.hint.i, s.hint.end, true, true); }
    if (s.introDone) for (let i = 0; i < L.n; i++) if (st.alive[i] && !s.live.has(i) && !E.covered(L, st, i)) headsOf(i, s.n[i].P);
    toppings(); lunges(); movers(false); lids(); badges(); movers(true); c.restore();
    c.save(); c.translate(sx, 0); steam(); particles(dt); c.restore(); hand(); texts();
  }
  function moodOf(i) { const s = S, m = s.moods[i]; if (m && m.until > now) return m.mood; if (E.frozen(s.L, s.st, i)) return 'sleep'; if (s.level.noodles[i].hot && !s.st.cool[i]) return 'sweat'; if (!freeze && (now + s.n[i].bl * 3) % s.n[i].bl < 130) return 'blink'; return s.press && s.press.i === i ? 'open' : 'idle'; }
  function headsOf(i, P) {
    const n = S.n[i], md = moodOf(i), pr = S.press && S.press.i === i ? 1.13 : 1, br = freeze ? 1 : 1 + .03 * Math.sin(now / 420 + n.rnd * 9); let look = 0;
    if (S.look && now - S.look.t < 1100) { const dx = S.look.x - P.headX, dy = S.look.y - P.headY, d = Math.hypot(dx, dy) || 1, lat = dy / d; look = lat > .4 ? 1 : lat < -.4 ? -1 : 0; }
    stamp(c, i, P.headX, P.headY, n.dir, md, pr * br, look); if (n.two) stamp(c, i, P.tailX, P.tailY, n.dir2, md, pr * br, 0);
  }
  function intro() { // the noodles pour in, tail first, a few at a time
    const s = S, L = s.L, el = now - s.t0, P = [];
    for (let i = 0; i < L.n; i++) { if (!s.st.alive[i] || E.covered(L, s.st, i) || s.live.has(i)) continue; const n = s.n[i], u = clamp((el - 160 - i / L.n * 300) / 330, 0, 1); if (u <= 0) continue; const p = N.pose(n.tr, 0, Math.max(.3, n.tr.len * outCubic(u)), { seed: n.seed, taperTail: !n.two, wave: { amp: .16 * (1 - u), ph: now / 60, pow: 0 } }); p.nocut = n.two; P.push([i, p, u]); }
    for (const q of P) N.shadow(c, q[1], .36); for (const q of P) drawBody(c, q[0], q[1]);
    for (const [i, p, u] of P) { const n = s.n[i], k = Math.max(.01, outBack(u, 2.4)); stamp(c, i, p.headX, p.headY, n.dir, 'idle', k); if (n.two) stamp(c, i, p.tailX, p.tailY, n.dir2, 'idle', k); }
    if (el > 460) for (const t of s.ties) if (tieOn(t)) knot(c, t);
  }
  function guide(i, e, all, gold) { // dotted line along the way out
    const L = S.L, n = S.n[i], ray = L.rays[i][e], d = e ? n.dir2 : n.dir, P = n.P, x = e ? P.tailX : P.headX, y = e ? P.tailY : P.headY, bl = all && !gold ? E.blocker(L, S.st, i, e) : null;
    const len = bl ? bl.steps + .05 : ray.filter(q => L.mask[q]).length, end = len + (bl ? .35 : .75), off = freeze ? .3 : (now / 260) % .5, col = gold ? '#fff29a' : bl ? '#ff6a5a' : all ? '#9dff7a' : '#ffffff';
    for (const [cc, r] of [['rgba(30,4,20,.6)', .125], [col, .085]]) { c.fillStyle = cc; for (let k = .72 + off; k < end - .15; k += .5) { c.beginPath(); c.arc(x + HX[d] * k, y + HY[d] * k, r, 0, 7); c.fill(); } }
    c.save(); c.translate(x + HX[d] * end, y + HY[d] * end); c.rotate(Math.atan2(HY[d], HX[d])); c.lineCap = c.lineJoin = 'round';
    for (const [cc, lw] of [['rgba(30,4,20,.65)', .26], [col, .14]]) { c.strokeStyle = cc; c.lineWidth = lw; c.beginPath(); if (bl) { c.moveTo(-.13, -.15); c.lineTo(.13, .15); c.moveTo(.13, -.15); c.lineTo(-.13, .15); } else { c.moveTo(-.12, -.2); c.lineTo(.1, 0); c.lineTo(-.12, .2); } c.stroke(); } c.restore();
  }
  function rectOf(cells) { const w = S.level.w, a = cells[0], z = cells[cells.length - 1], x0 = a % w, y0 = (a / w) | 0, ww = z % w - x0 + 1, hh = ((z / w) | 0) - y0 + 1; return { x: x0 + ww / 2, y: y0 + hh / 2, w: ww, h: hh }; }
  function toppings() {
    const s = S; (s.level.toppings || []).forEach((t, k) => {
      const q = s.topT[k]; if (!s.st.top[k] && !q) return; const R = rectOf(t.cells), im = spr[t.kind]; if (!im) return; const sz = R.w * (R.w > 1 ? 1.02 : 1.08); let sc = 1, dx = 0, dy = 0, rot = 0; const it = s.introDone ? 1 : outBack(clamp((now - s.t0 - 260) / 300, 0, 1), 2.4);
      if (q && q.bump) { const u = (now - q.t) / 260; if (u > 1) delete s.topT[k]; else { dx = q.dx * Math.sin(u * PI * 3) * .10 * (1 - u); dy = q.dy * Math.sin(u * PI * 3) * .10 * (1 - u); } }
      else if (q) { const u = (now - q.t) / T.pop; if (u >= 1) { if (!q.done) { q.done = 1; gulp(0); } return; } if (u > 0) { const e = inQuad(clamp((u - .25) / .75, 0, 1)); sc = 1 + .35 * Math.sin(Math.min(1, u * 2.2) * PI * .5) - .75 * e; dx = (s.mouth[0] - R.x) * e; dy = (s.mouth[1] - R.y) * e - 1.2 * Math.sin(u * PI); rot = u * 7; } }
      const S2 = sz * sc * it; if (S2 <= 0) return; if (!q || q.bump) { c.fillStyle = 'rgba(20,4,10,.34)'; c.beginPath(); c.ellipse(R.x + .06, R.y + .15, S2 * .44, S2 * .42, 0, 0, 7); c.fill(); }
      c.save(); c.translate(R.x + dx, R.y + dy); c.rotate(rot); c.drawImage(im, -S2 / 2, -S2 / 2, S2, S2); c.restore();
    });
  }
  function lids() {
    const s = S; (s.level.cloches || []).forEach((t, k) => {
      const q = s.lidT[k]; if (!s.st.lid[k] && !q) return; const R = rectOf(t.cells), ww = R.w, hh = R.h; let sc = 1, dy = 0, al = 1, rot = 0;
      if (q && q.jig) { const u = (now - q.t) / 380; if (u > 1) delete s.lidT[k]; else rot = Math.sin(u * PI * 5) * .05 * (1 - u); }
      else if (q) { const u = clamp((now - q.t) / T.lift, 0, 1); if (u >= 1) { delete s.lidT[k]; return; } const e = inQuad(u); sc = 1 + .30 * e; dy = -e * 6 - .3 * Math.sin(u * PI); al = 1 - Math.max(0, (u - .6) / .4); rot = -.35 * e; }
      const it = s.introDone ? 1 : Math.max(.01, outBack(clamp((now - s.t0 - 330) / 320, 0, 1), 1.6)); c.save(); c.translate(R.x, R.y + dy); c.rotate(rot); c.scale(sc * it, sc * it); c.globalAlpha = al; const box = (x, y, w, h, r, f) => { c.fillStyle = f; c.beginPath(); c.roundRect(x, y, w, h, r); c.fill(); };
      if (!q || q.jig) box(-ww / 2 + .06, -hh / 2 + .18, ww, hh, .7, 'rgba(20,4,10,.40)');
      const g = c.createLinearGradient(-ww / 2, -hh / 2, ww / 2, hh / 2); g.addColorStop(0, '#ffffff'); g.addColorStop(.4, '#b9c4dc'); g.addColorStop(.6, '#eef3ff'); g.addColorStop(1, '#7f8bb0');
      box(-ww / 2 + .02, -hh / 2 + .02, ww - .04, hh - .04, .72, '#4a5478'); box(-ww / 2 + .08, -hh / 2 + .07, ww - .16, hh - .17, .66, g); c.strokeStyle = '#d99a24'; c.lineWidth = .06; c.beginPath(); c.roundRect(-ww / 2 + .20, -hh / 2 + .19, ww - .40, hh - .41, .55); c.stroke();
      const im = spr.cloche; if (im) { const S2 = Math.min(ww, hh) * 1.10; c.drawImage(im, -S2 / 2, -S2 / 2, S2, S2); } c.restore();
    });
  }
  function badges() {
    const s = S, st = s.st; if (!s.introDone) return;
    for (let i = 0; i < s.L.n; i++) { if (!st.alive[i] || s.live.has(i) || E.covered(s.L, st, i)) continue; const n = s.level.noodles[i], ice = n.ice && st.out < n.ice, hot = n.hot && !st.cool[i]; if (!ice && !hot) continue; const v = (ice ? n.ice : n.hot) - st.out, pop = clamp((now - (s.badgeT || -9e9)) / 260, 0, 1), sc = (1 + .28 * Math.sin(pop * PI)) * (hot && v <= 2 && !freeze ? 1 + .10 * Math.sin(now / 90) : 1), m = s.n[i].mid; badge(c, m[0], m[1], v, ice ? 'ice' : 'hot', Math.max(.95, 27 / s.cell) * sc); }
  }
  function drain(b, bw, bh) { // broth runs out from the middle and the painting appears
    const u = clamp((now - S.drain) / T.drain, 0, 1), l = S.level, cx = l.w / 2, cy = l.h / 2, R = Math.hypot(l.w, l.h) * .66 * inOut(u); if (u >= 1) c.drawImage(b.empty, -b.pad, -b.pad, bw, bh);
    else { const p = new Path2D(); for (let k = 0; k <= 60; k++) { const a = k / 60 * PI * 2, r = R * (1 + .06 * Math.sin(a * 5 + now / 90) * (1 - u)); p.lineTo(cx + Math.cos(a) * r, cy + Math.sin(a) * r); } p.closePath(); c.save(); c.clip(b.inner); c.save(); c.clip(p); c.drawImage(b.empty, -b.pad, -b.pad, bw, bh); c.restore(); c.strokeStyle = 'rgba(60,10,10,.25)'; c.lineWidth = .5; c.stroke(p); c.strokeStyle = 'rgba(255,240,200,.9)'; c.lineWidth = .16; c.stroke(p); c.restore(); }
    if (u >= 1 && !freeze) { const k = ((now - S.drain - T.drain) / 1500) % 1; c.save(); c.clip(b.inner); c.globalAlpha = .32 * Math.sin(k * PI); c.translate(lerp(-2, l.w + 3, k), 0); c.rotate(.35); c.fillStyle = '#fff'; c.fillRect(-.35, -4, .5, l.h + 9); c.fillRect(.3, -4, .18, l.h + 9); c.restore(); }
  }

  /* ---------- noodles on the move ---------- */
  function launch(i, end, delay, pluck) {
    const s = S, n = s.n[i], pts = n.pts.map(p => p.slice()); if (end) pts.reverse(); const d = end ? n.dir2 : n.dir, h = pts[pts.length - 1], v = s.view, raw = [], u = 58 / s.cell;
    const mx = ((s.mouth[0] * s.cell + s.ox - v.x) / v.z - s.ox) / s.cell, my = ((s.mouth[1] * s.cell + s.oy - v.y) / v.z - s.oy) / s.cell; let ex = h[0], ey = h[1], out = 0;
    if (!pluck) { out = s.L.rays[i][end].filter(q => s.L.mask[q]).length + 1 + s.rim; ex += HX[d] * out; ey += HY[d] * out; pts.push([ex, ey]); }
    const A = N.track(pts); for (let k = 0; k < A.X.length; k++) raw.push([A.X[k], A.Y[k]]); raw.push([ex, ey]);
    // swing through the air into Udo's mouth, always arriving from below
    const sd = ex < mx ? -1 : 1; let P1, P2;
    if (pluck) { P1 = [ex, ey - 2.2 * u]; P2 = [mx + sd * .3 * u, my + 2.4 * u]; } else if (d === 2) { P1 = [ex + sd * .9 * u, ey + 4.6 * u]; P2 = [mx + sd * 5.6 * u, my + 4.6 * u]; } else if (d === 0) { P1 = [ex, ey - 1.1 * u]; P2 = [mx + sd * .5 * u, my + 1.9 * u]; } else { P1 = [ex + HX[d] * 2.5 * u, ey + .25 * u]; P2 = [mx + HX[d] * 2.5 * u, my + .75 * u]; }
    for (let k = 1; k <= 40; k++) { const t = k / 40, q = 1 - t; raw.push([q * q * q * ex + 3 * q * q * t * P1[0] + 3 * q * t * t * P2[0] + t * t * t * mx, q * q * q * ey + 3 * q * q * t * P1[1] + 3 * q * t * t * P2[1] + t * t * t * my]); }
    const Tk = N.even(raw), len = n.tr.len, total = Math.max(.5, Tk.len - len); s.live.add(i);
    s.movers.push({ i, T: Tk, len, total, out, t: now + (delay || 0), dur: clamp(330 + total * s.cell * .52, T.slurpMin, T.slurpMax), two: n.two, dough: doughOf(i), color: s.level.noodles[i].color, pluck, d, splash: 0 });
  }
  function movers(top) {
    for (const m of S.movers) {
      const t = now - m.t, u = (t - T.antic) / m.dur; let hd, tl = 0, thin = 1, wave = null, bulge = null, inAir = false;
      if (t < T.antic) { const q = Math.sin(clamp(t / T.antic, 0, 1) * PI * .5); hd = m.len - .24 * q; thin = 1 + .12 * q; }
      else {
        const e = x => x <= 0 ? 0 : Math.pow(x, 1.75); hd = Math.min(m.T.len, m.len - .24 * (1 - Math.min(1, u * 6)) + m.total * e(Math.min(1, u))); tl = Math.min(m.T.len, (m.total + m.len) * e((u - .10) / 1.16));
        const L = Math.max(.2, hd - tl), ph = ((now / 1.6) % 1000) / 200; thin = clamp(Math.sqrt(m.len / L), .60, 1.1); inAir = hd > m.len + m.out;
        wave = { amp: Math.min(.55, .10 + .75 * u) * (inAir ? 1 : .35), ph: -now / 34, k: 1.5, pow: .8 }; bulge = [{ s: tl + ph % Math.max(1, L), amp: .22, r: .5 }, { s: tl + (ph + 2.5) % Math.max(1, L), amp: .22, r: .5 }];
      }
      if ((inAir || !!m.pluck) !== top || hd - tl < .15) continue;
      const P = N.pose(m.T, tl, hd, { seed: S.n[m.i].seed, taperTail: !m.two, thin, wave, bulge });
      if (inAir || m.pluck) { c.save(); c.translate(.25, .55); c.fillStyle = 'rgba(20,4,16,.16)'; N.strip(c, P, 1, 0, 0, .04); c.restore(); } else N.shadow(c, P, .30);
      const gone = hd >= m.T.len - .01; if (gone) for (let k = 0; k < P.n; k++) { const q = (P.n - 1 - k) * .1; if (q < 1.4) P.hw[k] *= .50 + .50 * q / 1.4; }   // narrows at the lips
      if (m.dough === HOT) { c.fillStyle = 'rgba(255,170,40,.35)'; N.strip(c, P, 1, 0, 0, .10); } N.body(c, P, m.color, { dough: m.dough, nocut: m.two });
      if (!gone) { const q = Math.min(1, Math.max(0, u) * 3); N.head(c, P.headX, P.headY, P.hdx, P.hdy, m.color, { dough: m.dough, mood: t < T.antic ? 'happy' : 'open', sq: t < T.antic ? -.12 : .16 * q, scale: Math.max(.74, Math.min(1.05, thin)) }); }
      if (m.two) N.head(c, P.tailX, P.tailY, P.x[0] - P.x[1], P.y[0] - P.y[1], m.color, { dough: m.dough, mood: 'happy', scale: Math.max(.7, thin) });
    }
  }
  function lunges() { // a blocked noodle darts forward, hits, and springs back
    for (const g of S.lunges) {
      const t = now - g.t, reach = g.steps + .30, q = t - g.dur; let d; if (t < g.dur) { const u = t / g.dur; d = u < .3 ? -.20 * Math.sin(u / .3 * PI) : reach * inQuad((u - .3) / .7); } else d = reach * (1 - outBack(clamp(q / T.lungeBack, 0, 1), 1.4));
      const P = N.pose(g.T, Math.max(0, d), g.len + Math.min(d, reach), { seed: S.n[g.i].seed, taperTail: !g.two, thin: 1 + .10 * Math.sin(clamp(q / 160, 0, 1) * PI) }); P.nocut = g.two; N.shadow(c, P, .34); drawBody(c, g.i, P);
      N.head(c, P.headX, P.headY, g.dx, g.dy, S.level.noodles[g.i].color, { dough: doughOf(g.i), mood: q > -20 ? 'ouch' : 'open', sq: q > 0 && q < 200 ? -.30 * (1 - q / 200) : 0 }); if (g.two) N.head(c, P.tailX, P.tailY, P.x[0] - P.x[1], P.y[0] - P.y[1], S.level.noodles[g.i].color, { dough: doughOf(g.i), mood: 'ouch' });
    }
  }
  function lunge(ev) {
    const s = S, i = ev.who, n = s.n[i]; if (s.live.has(i)) return impact({ i, ev }); const pts = n.pts.map(p => p.slice()); if (ev.end) pts.reverse(); const d = ev.end ? n.dir2 : n.dir, h = pts[pts.length - 1]; pts.push([h[0] + HX[d] * (ev.steps + 1), h[1] + HY[d] * (ev.steps + 1)]);
    s.live.add(i); s.dirty = true; s.lunges.push({ i, ev, T: N.track(pts), len: n.tr.len, steps: ev.steps, dx: HX[d], dy: HY[d], two: n.two, t: now, dur: T.lunge + T.lungePerCell * ev.steps, x: h[0] + HX[d] * (ev.steps + .5), y: h[1] + HY[d] * (ev.steps + .5) });
  }
  function impact(g) {
    const s = S, ev = g.ev; s.shake = now; Sound.play('bonk'); buzz(30); s.moods[g.i] = { mood: 'ouch', until: now + 700 }; if (ev.by === 'noodle') s.moods[ev.id] = { mood: 'ouch', until: now + 700 }; if (ev.by === 'topping' && s.st.top[ev.id]) s.topT[ev.id] = { bump: 1, t: now, dx: g.dx || 0, dy: g.dy || 0 }; if (ev.by === 'cloche' && s.st.lid[ev.id]) s.lidT[ev.id] = { jig: 1, t: now };
    if (g.x !== undefined) for (let k = 0; k < 6; k++) { const a = k / 6 * PI * 2 + .3, p = scr(g.x, g.y); s.parts.push({ k: 'star', x: p[0], y: p[1], vx: Math.cos(a) * 150, vy: Math.sin(a) * 150 - 40, g: 240, life: .55, age: 0, r: 8, rot: a, vr: 6, col: '#ffe04a' }); }
    udoMood('hurt', 620); if (cb.hearts) cb.hearts(s.st.hearts, !s.level.safe); if (s.st.status === 'lost') lose(620);
  }
  function lose(ms) { const s = S; if (s.lostSent) return; s.lostSent = 1; setTimeout(() => { if (S === s && cb.lost) cb.lost(); }, ms); }
  function scr(x, y) { const v = S.view; return [(S.ox + x * S.cell) * v.z + v.x, (S.oy + y * S.cell) * v.z + v.y]; }
  function gulp(ci) { const s = S; s.udo.sqT = now; udoMood('chew', 420); const x = s.lay.udoX, y = s.lay.udoY - s.lay.udoH * .37, col = N.DOUGH[ci].mid; for (let k = 0; k < 5; k++) s.parts.push({ k: 'drop', x, y, vx: (Math.random() - .5) * 220, vy: -60 - Math.random() * 120, g: 640, life: .5, age: 0, r: 2.4 + Math.random() * 2.4, col: k & 1 ? col : '#ffd98a' }); }
  function spray(bx, by, dx, dy, b, n) { const p = scr(bx, by); Sound.play('broth_drop'); for (let k = 0; k < n; k++) { const a = (Math.random() - .5) * 1.7, v = 90 + Math.random() * 190, vx = dx * Math.cos(a) - dy * Math.sin(a), vy = dx * Math.sin(a) + dy * Math.cos(a); S.parts.push({ k: 'drop', x: p[0], y: p[1], vx: vx * v, vy: vy * v - 70, g: 620, life: .55 + Math.random() * .2, age: 0, r: 1.5 + Math.random() * 2.5, col: k % 3 ? b[3] : b[0] }); } }
  function step() {
    const s = S;
    for (let k = s.movers.length - 1; k >= 0; k--) { const m = s.movers[k], u = (now - m.t - T.antic) / m.dur; if (!m.splash && u > .30 && !m.pluck) { m.splash = 1; const q = N.at(m.T, m.len + m.out - s.rim * .5); spray(q[0], q[1], HX[m.d], HY[m.d], Bowl.BROTH[s.world - 1], 7); } if (u >= 1.26) { s.movers.splice(k, 1); s.live.delete(m.i); gulp(m.color); } }
    for (let k = s.lunges.length - 1; k >= 0; k--) { const g = s.lunges[k], t = now - g.t; if (!g.hit && t > g.dur) { g.hit = 1; impact(g); } if (t > g.dur + T.lungeBack) { s.lunges.splice(k, 1); if (!s.movers.some(m => m.i === g.i)) s.live.delete(g.i); s.dirty = true; } }
    if (!freeze && s.introDone && now > s.nextRipple && s.drain < 0) { const a = []; for (let i = 0; i < s.L.n; i++) if (s.st.alive[i] && !s.live.has(i) && !E.frozen(s.L, s.st, i) && !E.covered(s.L, s.st, i)) a.push(i); if (a.length) s.ripple.push({ i: a[(Math.random() * a.length) | 0], t: now }); s.ripple = s.ripple.filter(r => now - r.t < 950); s.nextRipple = now + 420 + Math.random() * 700; }
    if (s.ending && !s.movers.length) finish();
  }

  /* ---------- Udo, steam, particles, words ---------- */
  function udoMood(m, ms) { S.udo.mood = m; S.udo.until = now + ms; }
  function drawUdo(G) {
    const s = S, u = s.udo, h = G.udoH, idle = !freeze && now - s.lastTap > 22000; let m = 'idle'; if (s.drain >= 0) m = 'happy'; else if (s.movers.length && u.mood !== 'hurt') m = 'open'; else if (u.until > now) m = u.mood; else if (s.st.hearts === 1 && !s.level.safe) m = 'worry'; else if (idle || (!freeze && now % 3700 < 120)) m = 'sleep';
    const im = spr['udo_' + m] || spr.udo_idle; if (!im) return; const q = clamp((now - u.sqT) / T.gulp, 0, 1), sq = q < 1 ? Math.sin(q * PI) * .10 : 0, br = freeze ? 0 : Math.sin(now / 520) * .012, hop = s.drain >= 0 && !freeze ? Math.abs(Math.sin((now - s.drain) / 190)) * 12 : 0, lean = s.movers.length ? Math.sin(now / 60) * .012 : 0;
    c.save(); c.beginPath(); c.rect(0, 0, W, G.edge - 7); c.clip(); c.translate(G.udoX, G.udoY - hop); c.rotate(lean); c.scale(1 + sq - br, 1 - sq + br); c.drawImage(im, -h / 2, -h, h, h); const hat = spr[s.o.hat]; if (hat) { const hh = h * 704 / 512; c.drawImage(hat, -h / 2, -hh, h, hh); } c.restore();
    if (idle) { c.fillStyle = '#fff'; c.font = '700 18px DynaPuff'; for (let k = 0; k < 3; k++) { const t = (now / 1600 + k / 3) % 1; c.globalAlpha = Math.sin(t * PI); c.fillText('z', G.udoX + h * .3 + t * 24, G.udoY - h * .6 - t * 34); } c.globalAlpha = 1; }
  }
  let puff = null; function puffImg() { if (puff) return puff; puff = document.createElement('canvas'); puff.width = puff.height = 128; const x = puff.getContext('2d'), g = x.createRadialGradient(64, 64, 4, 64, 64, 62); g.addColorStop(0, 'rgba(255,250,240,.55)'); g.addColorStop(.5, 'rgba(255,250,240,.22)'); g.addColorStop(1, 'rgba(255,250,240,0)'); x.fillStyle = g; x.fillRect(0, 0, 128, 128); return puff; }
  function steam() { if (S.drain >= 0) return; const im = puffImg(), b = S.bb, x0 = S.ox + b.x0 * S.cell, x1 = S.ox + b.x1 * S.cell, y0 = S.oy + b.y0 * S.cell, t = freeze ? 3300 : now; for (let k = 0; k < 9; k++) { const u = (t / 5200 + k * .137) % 1, x = lerp(x0, x1, .12 + .76 * ((k * .377) % 1)) + Math.sin(u * 5 + k * 2) * 12, y = y0 + 40 - u * 90, r = 34 + u * 46; c.globalAlpha = .42 * Math.sin(u * PI); c.drawImage(im, x - r, y - r, r * 2, r * 2); } c.globalAlpha = 1; }
  function starPath(r) { c.beginPath(); for (let k = 0; k < 10; k++) { const a = k * PI / 5, q = k & 1 ? r * .48 : r; c.lineTo(Math.sin(a) * q, -Math.cos(a) * q); } c.closePath(); }
  function particles(dt) {
    const a = S.parts;
    for (let k = a.length - 1; k >= 0; k--) {
      const p = a[k]; p.age += dt; if (p.age > p.life) { a.splice(k, 1); continue; } if (p.age < 0) continue; p.vy += (p.g || 0) * dt; p.x += p.vx * dt; p.y += p.vy * dt; p.rot = (p.rot || 0) + (p.vr || 0) * dt; const u = p.age / p.life, al = u > .7 ? (1 - u) / .3 : 1; c.save(); c.translate(p.x, p.y); c.globalAlpha = al;
      if (p.k === 'drop') { const v = Math.min(1.7, 1 + Math.hypot(p.vx, p.vy) / 500); c.rotate(Math.atan2(p.vy, p.vx)); c.fillStyle = 'rgba(60,12,6,.45)'; c.beginPath(); c.ellipse(0, 0, p.r * v + 1, p.r + 1, 0, 0, 7); c.fill(); c.fillStyle = p.col; c.beginPath(); c.ellipse(0, 0, p.r * v, p.r, 0, 0, 7); c.fill(); c.fillStyle = 'rgba(255,255,255,.75)'; c.beginPath(); c.arc(-p.r * .2, -p.r * .3, p.r * .3, 0, 7); c.fill(); }
      else if (p.k === 'star') { c.rotate(p.rot); c.fillStyle = '#8a4a00'; starPath(p.r * (1.25 - .4 * u)); c.fill(); c.fillStyle = p.col; starPath(p.r * (1 - .4 * u)); c.fill(); }
      else if (p.k === 'shard') { c.rotate(p.rot); for (const [col, q] of [['rgba(255,255,255,.95)', 1], [p.col, .6]]) { c.fillStyle = col; c.beginPath(); c.moveTo(-p.r * q, p.r * .4 * q); c.lineTo(0, -p.r * q); c.lineTo(p.r * .8 * q, p.r * .5 * q); c.closePath(); c.fill(); } }
      else if (p.k === 'puff') { const r = p.r * (1 + u * 1.4); c.globalAlpha = al * .8; c.drawImage(puffImg(), -r, -r, r * 2, r * 2); }
      else if (p.k === 'conf') { c.rotate(p.rot); c.lineCap = 'round'; const f = Math.cos(p.age * 7 + p.rot), w = p.r; for (const [col, lw] of [[N.mix(p.col, '#30101a', .45), 7], [p.col, 5], ['rgba(255,255,255,.65)', 1.4]]) { c.strokeStyle = col; c.lineWidth = lw; c.beginPath(); c.moveTo(-w, 0); c.bezierCurveTo(-w * .4, -w * f, w * .4, w * f, w, 0); c.stroke(); } }
      c.restore();
    }
  }
  function texts() {
    const a = S.texts;
    for (let k = a.length - 1; k >= 0; k--) {
      const p = a[k], u = (now - p.t) / p.life; if (u >= 1) { a.splice(k, 1); continue; } const s = u < .25 ? outBack(u / .25, 2.6) : 1; c.save(); c.font = `700 ${p.size}px DynaPuff`; const w = c.measureText(p.s).width / 2 + 20; c.translate(clamp(p.x, w, W - w), p.y - 26 * outCubic(u)); c.rotate(p.rot || 0); c.scale(s, s); c.globalAlpha = u > .75 ? (1 - u) / .25 : 1; c.textAlign = 'center'; c.textBaseline = 'middle'; c.lineJoin = 'round';
      if (p.pill) { const q = c.measureText(p.s).width + 26; c.fillStyle = 'rgba(40,14,44,.94)'; c.beginPath(); c.roundRect(-q / 2, -p.size, q, p.size * 2, p.size); c.fill(); c.fillStyle = '#fff'; c.fillText(p.s, 0, 1); } else { c.lineWidth = p.size * .36; c.strokeStyle = '#4a1024'; c.strokeText(p.s, 0, 2); c.lineWidth = p.size * .2; c.strokeStyle = '#fff'; c.strokeText(p.s, 0, 0); c.fillStyle = p.col || '#ff5a2a'; c.fillText(p.s, 0, 0); } c.restore();
    }
  }
  function say(s, x, y, o) { S.texts = S.texts.filter(p => !(p.pill && o && o.pill)); S.texts.push(Object.assign({ s, x, y, t: now, life: 1100, size: 26 }, o)); }
  function hand() { // Udo's dough hand shows where to tap
    const s = S, h = s.coachHand || s.hintHand; if (!h || !s.introDone || !s.st.alive[h.i] || s.live.has(h.i)) return; const P = s.n[h.i].P, [x, y] = scr(h.end ? P.tailX : P.headX, h.end ? P.tailY : P.headY), u = freeze ? .1 : (now / 1100) % 1, q = u < .5 ? Math.sin(u * 2 * PI) : 0;
    c.save(); c.translate(x + 4 + 6 * (1 - q), y + 6 + 12 * (1 - q)); if (u > .24 && u < .8 && !freeze) { const r = (u - .24) / .56; c.strokeStyle = `rgba(255,255,255,${1 - r})`; c.lineWidth = 4; c.beginPath(); c.arc(-4, -6, 10 + r * 34, 0, 7); c.stroke(); } c.rotate(-.45); c.scale(1 - q * .08, 1 - q * .08);
    const g = c.createLinearGradient(-14, 0, 24, 50); g.addColorStop(0, '#fff4df'); g.addColorStop(1, '#eeb983'); c.beginPath(); c.moveTo(-8, 8); c.bezierCurveTo(-8, -7, 9, -7, 9, 8); c.lineTo(9, 26); c.bezierCurveTo(22, 22, 36, 28, 35, 44); c.bezierCurveTo(35, 64, 22, 72, 8, 72); c.bezierCurveTo(-10, 72, -20, 60, -19, 46); c.bezierCurveTo(-18, 36, -13, 34, -8, 34); c.closePath(); c.lineWidth = 5; c.lineJoin = 'round'; c.strokeStyle = '#5a2a1a'; c.stroke(); c.fillStyle = g; c.fill();
    c.fillStyle = 'rgba(255,255,255,.75)'; c.beginPath(); c.ellipse(-2.5, 6, 2.4, 6, 0, 0, 7); c.fill(); c.strokeStyle = 'rgba(140,70,40,.5)'; c.lineWidth = 2; c.lineCap = 'round'; c.beginPath(); c.moveTo(11, 30); c.quadraticCurveTo(14, 38, 11, 45); c.moveTo(20, 30); c.quadraticCurveTo(23, 38, 20, 45); c.stroke(); c.fillStyle = '#e8372c'; c.beginPath(); c.roundRect(-17, 68, 48, 13, 6); c.fill(); c.fillStyle = 'rgba(255,255,255,.35)'; c.fillRect(-12, 70, 38, 3); c.restore();
  }
  function buzz(ms) { if (opt.haptics && navigator.vibrate) try { navigator.vibrate(ms); } catch (e) { } }

  /* ---------- input ---------- */
  const ptr = new Map(); let pinch = null;
  function pick(px, py) { // nearest noodle to the finger; small boards of cells get a wider catch area
    const v = S.view, qx = ((px - v.x) / v.z - S.ox) / S.cell, qy = ((py - v.y) / v.z - S.oy) / S.cell, L = S.L, w = S.level.w; let bi = -1, bd = .72 + Math.max(0, (34 - S.cell * v.z) / 60), be = 0;
    for (let i = 0; i < L.n; i++) { if (!S.st.alive[i] || S.live.has(i)) continue; const p = S.level.noodles[i].path; for (let k = 0; k < p.length; k++) { const x = p[k] % w + .5, y = ((p[k] / w) | 0) + .5; let d = Math.max(Math.abs(qx - x), Math.abs(qy - y)); if (k === 0) d -= .06; if (k < p.length - 1) d = Math.min(d, Math.max(Math.abs(qx - (x + p[k + 1] % w + .5) / 2), Math.abs(qy - (y + ((p[k + 1] / w) | 0) + .5) / 2))); if (d < bd) { bd = d; bi = i; be = S.n[i].two && k >= p.length / 2 ? 1 : 0; } } }
    return bi < 0 ? null : { i: bi, end: be };
  }
  function clampView() { const v = S.view; v.z = clamp(v.z, 1, 2.4); if (v.z < 1.02) { v.z = 1; v.x = v.y = 0; return; } v.x = clamp(v.x, W - W * v.z, 0); v.y = clamp(v.y, S.lay.boardBot * (1 - v.z), S.lay.boardTop * (1 - v.z)); }
  function zoomAt(x, y, z) { const v = S.view; z = clamp(z, 1, 2.4); v.x = x - (x - v.x) * z / v.z; v.y = y - (y - v.y) * z / v.z; v.z = z; clampView(); }
  const GUARD = 300; let openAt = 0;   // the second half of a double tap on Next, Try again or Got it must not hit a noodle
  function down(e) { if (!S || S.st.status !== 'play' || S.paused || performance.now() - openAt < GUARD) return; ptr.set(e.pointerId, [e.offsetX, e.offsetY]); Sound.unlock(); if (ptr.size === 2) { S.press = null; const a = [...ptr.values()]; pinch = { d: Math.hypot(a[0][0] - a[1][0], a[0][1] - a[1][1]), z: S.view.z }; return; } S.lastTap = now; const h = pick(e.offsetX, e.offsetY); S.press = h && { i: h.i, end: h.end, t: now }; S.drag = { x: e.offsetX, y: e.offsetY, vx: S.view.x, vy: S.view.y }; }
  function move(e) {
    if (!S || !ptr.has(e.pointerId)) return; ptr.set(e.pointerId, [e.offsetX, e.offsetY]);
    if (ptr.size === 2 && pinch) { const a = [...ptr.values()]; zoomAt((a[0][0] + a[1][0]) / 2, (a[0][1] + a[1][1]) / 2, pinch.z * Math.hypot(a[0][0] - a[1][0], a[0][1] - a[1][1]) / pinch.d); return; }
    if (S.view.z > 1 && S.drag && Math.hypot(e.offsetX - S.drag.x, e.offsetY - S.drag.y) > 12) { S.press = null; S.view.x = S.drag.vx + e.offsetX - S.drag.x; S.view.y = S.drag.vy + e.offsetY - S.drag.y; clampView(); return; }
    if (S.press) { const h = pick(e.offsetX, e.offsetY); if (!h || h.i !== S.press.i) S.press = null; else S.press.end = h.end; }   // slide off to cancel
  }
  function up(e) { ptr.delete(e.pointerId); if (ptr.size < 2) pinch = null; if (!S) return; const p = S.press; S.press = null; S.drag = null; if (p && S.st.status === 'play' && !S.paused) act(p.i, p.end); }

  /* ---------- one tap, from rules to motion ---------- */
  function act(i, end) {
    const s = S; if (!s || s.st.status !== 'play' || s.live.has(i)) return []; s.lastTap = now; s.hint = s.hintHand = null; if (!s.introDone) { s.introDone = true; s.dirty = true; } s.look = { x: s.n[i].mid[0], y: s.n[i].mid[1], t: now };
    if (s.mode === 'sticks') { const r = E.pluck(s.L, s.st, i); if (!r.events.length) { say(cb.text('covered'), W / 2, s.lay.boardTop + 40, { pill: 1, size: 15 }); return []; } s.mode = null; if (cb.used) cb.used('sticks'); return apply(r, i); }
    return apply(E.tap(s.L, s.st, i, end), i);
  }
  function apply(r, i) {
    const s = S, ev = r.events; if (!ev.length) return ev; let k = 0; const [x, y] = scr(s.n[i].mid[0], s.n[i].mid[1]), go = ev.filter(e => e.type === 'slurp' || e.type === 'pluck');
    for (const e of go) launch(e.i, e.end || 0, k++ * 60, e.type === 'pluck');           // movers must see the noodle as it looked before
    s.st = r.state; s.dirty = true;
    for (const e of ev) {
      if (e.type === 'bonk') { s.combo = 0; lunge(e); if (cb.bonk) cb.bonk(e); }
      else if (e.type === 'frozen') { Sound.play('ice_crack'); buzz(12); s.badgeT = now; say(cb.text('frozen', e.left), x, y - 34, { pill: 1, size: 15, life: 1400 }); }
      else if (e.type === 'covered') { s.lidT[e.cloche] = { jig: 1, t: now }; Sound.play('ice_crack'); say(cb.text('covered'), x, y - 34, { pill: 1, size: 15, life: 1600 }); }
      else if (e.type === 'pop') { s.topT[e.topping] = { t: now + 240 }; setTimeout(() => { if (S === s) Sound.play('topping_pop'); }, 260); }
      else if (e.type === 'lift') { s.lidT[e.cloche] = { t: now + 60 }; const R = rectOf(s.level.cloches[e.cloche].cells), q0 = scr(R.x, R.y); Sound.play('cloche_lift'); for (let q = 0; q < 10; q++) s.parts.push({ k: 'puff', x: q0[0] + (Math.random() - .5) * 70, y: q0[1] + (Math.random() - .5) * 60, vx: (Math.random() - .5) * 50, vy: -30 - Math.random() * 40, life: .9, age: -.1 * Math.random(), r: 30 }); }
      else if (e.type === 'thaw') { const P = s.n[e.i].P; setTimeout(() => { if (S === s) Sound.play('ice_crack'); }, 120); for (let q = 0; q < P.n; q += 3) { const z = scr(P.x[q], P.y[q]); s.parts.push({ k: 'shard', x: z[0], y: z[1], vx: (Math.random() - .5) * 190, vy: -70 - Math.random() * 120, g: 560, life: .7, age: 0, r: 5 + Math.random() * 5, rot: Math.random() * 6, vr: 8, col: '#9fdcf7' }); } s.moods[e.i] = { mood: 'happy', until: now + 900 }; }
      else if (e.type === 'burn') { const m = scr(s.n[e.i].mid[0], s.n[e.i].mid[1]); Sound.play('burn'); buzz(40); s.shake = now; s.moods[e.i] = { mood: 'ouch', until: now + 900 }; for (let q = 0; q < 8; q++) s.parts.push({ k: 'puff', x: m[0], y: m[1], vx: (Math.random() - .5) * 70, vy: -50 - Math.random() * 40, life: .9, age: 0, r: 22 }); say(cb.text('burned'), m[0], m[1] - 30, { pill: 1, size: 15, life: 1500 }); udoMood('hurt', 600); if (cb.hearts) cb.hearts(r.state.hearts, true); }
    }
    if (go.length) {
      s.badgeT = now; s.combo = now - s.comboT < T.combo ? s.combo + 1 : 1; s.comboT = now; const cn = Math.min(5, s.combo); Sound.play(s.level.noodles[i].path.length > 5 ? 'slurp_long' : 'slurp_short', 1 + .06 * (cn - 1)); buzz(10); if (s.combo >= 2) Sound.play('combo' + cn);
      if (s.combo === 3 || s.combo === 5 || s.combo === 8 || (s.combo > 8 && s.combo % 5 === 0)) say(cb.text('combo', s.combo), W / 2, s.lay.boardTop + 50, { size: s.combo > 5 ? 34 : 29, rot: -.06, life: 950, col: s.combo > 7 ? '#ff2f6a' : s.combo > 4 ? '#ff7a12' : '#2f9a3f' });
      if (cb.slurped) cb.slurped(go.length, s.combo);
    }
    if (r.state.status === 'won') s.ending = now; if (r.state.status === 'lost' && !ev.some(e => e.type === 'bonk')) lose(800);
    if (cb.moved) cb.moved(ev); return ev;
  }
  function finish() {
    const s = S; if (s.drain >= 0) return; s.ending = 0; s.drain = now; Sound.play('win'); buzz(60);
    for (let k = 0; k < 54; k++) s.parts.push({ k: 'conf', x: W * Math.random(), y: s.lay.edge - 30 - Math.random() * 60, vx: (Math.random() - .5) * 160, vy: -160 - Math.random() * 240, g: 330, life: 2.3, age: -Math.random() * .5, r: 9 + Math.random() * 6, rot: Math.random() * 6, vr: (Math.random() - .5) * 8, col: N.DOUGH[(Math.random() * 8) | 0].mid });
    setTimeout(() => { if (S === s && cb.won) cb.won(E.stars(s.st)); }, 1500);
  }
  /* A still board for the rule cards, drawn with the same code as the game. */
  function demo(ctx, level, w, h, k, world) {
    const keep = [S, c, K, W, H, running]; heads.clear(); const L = E.compile(level), B = Bowl.bounds(level), rim = 12, bw = B.x1 - B.x0, bh = B.y1 - B.y0, cell = Math.min((w - 2 * rim - 34) / bw, (h - 2 * rim - 22) / bh);
    c = ctx; K = k; S = { L, level, st: E.start(L), o: {}, world, movers: [], lunges: [], live: new Set(), moods: {}, topT: {}, lidT: {}, introDone: true, drain: -1, cell, rim: rim / cell, view: { z: 1, x: 0, y: 0 }, bb: B, mouth: [0, 0], look: null, press: null };
    S.ox = w / 2 - (B.x0 + bw / 2) * cell; S.oy = h / 2 - 4 - (B.y0 + bh / 2) * cell; S.bowl = Bowl.build(level, cell * K, S.rim, world - 1, world, 0); N.env.broth = Bowl.BROTH[world - 1][3]; prepare(); bake(); const f = freeze; freeze = true;
    c.setTransform(K, 0, 0, K, 0, 0); c.translate(S.ox, S.oy); c.scale(cell, cell); const b = S.bowl, z = cell * K; c.drawImage(b.full, -b.pad, -b.pad, b.full.width / z, b.full.height / z); c.drawImage(S.still, -b.pad, -b.pad, b.full.width / z, b.full.height / z); for (let i = 0; i < L.n; i++) if (!E.covered(L, S.st, i)) headsOf(i, S.n[i].P); toppings(); lids(); badges();
    freeze = f; [S, c, K, W, H, running] = keep; heads.clear();
  }
  return {
    demo, init, resize, start, stop, frame, act, layout, safe, T, opt, say, get S() { return S; }, setFreeze(v) { freeze = v; },
    hint() { if (!S) return null; const h = E.hint(S.L, S.st); if (h) { S.hint = S.hintHand = h; Sound.play('hint'); } return h; }, coach(h) { if (S) S.coachHand = h; }, peek(ms) { if (S) S.peekT = now + ms; }, sticks(on) { if (S) S.mode = on ? 'sticks' : null; },
    revive(n) { S.st = E.revive(S.st, n); S.lostSent = 0; S.lastTap = now; if (cb.hearts) cb.hearts(S.st.hearts); }, pause(v) { if (S) { if (S.paused && !v) openAt = performance.now(); S.paused = v; S.press = null; } },
    at(i, e) { const P = S.n[i].P; return scr(e ? P.tailX : P.headX, e ? P.tailY : P.headY); }
  };
})();
