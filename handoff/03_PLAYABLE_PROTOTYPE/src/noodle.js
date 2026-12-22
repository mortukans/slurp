/* Noodle drawing. Everything is measured in cells (1 = one board cell) and scaled by the caller.
   A noodle is a strip along a track. Each layer is a filled strip with its own width and a small shift towards the light,
   which is what makes the bends look round. Same method works in Core Graphics or as SKShapeNode fills. */
const Noodle = (function () {
  const W = .84;                        // body width in cells
  const LX = -.55, LY = -.83;           // light direction (top left)
  function hx(h) { return [1, 3, 5].map(i => parseInt(h.substr(i, 2), 16)); }
  function mix(a, b, t) { const A = hx(a), B = hx(b); return '#' + A.map((v, i) => Math.round(v + (B[i] - v) * t).toString(16).padStart(2, '0')).join(''); }
  function rgba(h, a) { const c = hx(h); return `rgba(${c[0]},${c[1]},${c[2]},${a})`; }
  /* edge, dark, mid, light = four steps of one dough, from the wet outline to the soft core; pat = pattern, ink = pattern colour */
  const DOUGH = [
    { name: 'wheat',   edge: '#a35a08', dark: '#eea02c', mid: '#ffc750', light: '#fff0b4', pat: 'plain',  ink: '#d98a14' },
    { name: 'beet',    edge: '#96203f', dark: '#dd4a6c', mid: '#f77c95', light: '#ffd0d6', pat: 'duo',    ink: '#fff0ee' },
    { name: 'spinach', edge: '#3f6a10', dark: '#7bb02c', mid: '#a5d44e', light: '#e6f7ac', pat: 'fleck',  ink: '#3f7d12' },
    { name: 'squid',   edge: '#1d1930', dark: '#443f5e', mid: '#666082', light: '#aaa4c6', pat: 'line',   ink: '#d3cfe8' },
    { name: 'pea',     edge: '#1f4c94', dark: '#4c8ce0', mid: '#7db4f6', light: '#d5eaff', pat: 'core',   ink: '#f1f9ff' },
    { name: 'ube',     edge: '#5a2a92', dark: '#9462d2', mid: '#b98cee', light: '#ead8ff', pat: 'dot',    ink: '#fbf3ff' },
    { name: 'udon',    edge: '#a07c4c', dark: '#e6cb9b', mid: '#fbebc9', light: '#fffdf4', pat: 'sesame', ink: '#4a3624' },
    { name: 'carrot',  edge: '#a33a08', dark: '#ee7424', mid: '#ff9a4a', light: '#ffdcb0', pat: 'ridge',  ink: '#c04a0c' }
  ];
  const env = { broth: '#ffb84a' };      // colour that the soup throws back on the dough, set per place
  const STEP = .1, WAVE = .042, PLUMP = .13;
  /* pts: corner points in cells. Returns evenly spaced points with rounded corners. */
  function track(pts, rad) {
    rad = rad || .5; const raw = [pts[0]];
    for (let i = 1; i < pts.length - 1; i++) {
      const a = pts[i - 1], b = pts[i], c = pts[i + 1], d1 = Math.hypot(a[0] - b[0], a[1] - b[1]), d2 = Math.hypot(c[0] - b[0], c[1] - b[1]);
      const cross = (b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0]);
      if (Math.abs(cross) < 1e-6) { raw.push(b); continue; }
      const r = Math.min(rad, d1 / 2 + (i === 1 ? d1 / 2 : 0), d2 / 2 + (i === pts.length - 2 ? d2 / 2 : 0));
      const p = [b[0] + (a[0] - b[0]) / d1 * r, b[1] + (a[1] - b[1]) / d1 * r], q = [b[0] + (c[0] - b[0]) / d2 * r, b[1] + (c[1] - b[1]) / d2 * r];
      const n = Math.max(6, Math.ceil(r * 14)), k = .56;           // cubic close to a true quarter circle
      const p1 = [p[0] + (b[0] - p[0]) * k, p[1] + (b[1] - p[1]) * k], q1 = [q[0] + (b[0] - q[0]) * k, q[1] + (b[1] - q[1]) * k];
      for (let j = 0; j <= n; j++) { const t = j / n, u = 1 - t; raw.push([u * u * u * p[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * q1[0] + t * t * t * q[0], u * u * u * p[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * q1[1] + t * t * t * q[1]]); }
    }
    raw.push(pts[pts.length - 1]); return even(raw);
  }
  function even(raw) {
    const X = [raw[0][0]], Y = [raw[0][1]]; let px = raw[0][0], py = raw[0][1], need = STEP;
    for (let i = 1; i < raw.length; i++) {
      let dx = raw[i][0] - px, dy = raw[i][1] - py, d = Math.hypot(dx, dy);
      while (d >= need) { px += dx / d * need; py += dy / d * need; X.push(px); Y.push(py); dx = raw[i][0] - px; dy = raw[i][1] - py; d = Math.hypot(dx, dy); need = STEP; }
      px = raw[i][0]; py = raw[i][1]; need -= d; if (need < 1e-6) { X.push(px); Y.push(py); need = STEP; }
    }
    return { X, Y, len: (X.length - 1) * STEP };
  }
  function at(T, s) { const f = Math.max(0, Math.min(T.X.length - 1.001, s / STEP)), i = f | 0, t = f - i; return [T.X[i] + (T.X[i + 1] - T.X[i]) * t, T.Y[i] + (T.Y[i + 1] - T.Y[i]) * t]; }

  /* A pose = the visible strip: points, normals and half widths. from/to are positions on the track (tail .. head).
     opt: thin (width factor), taperTail, taperHead, wave {amp, k, ph, pow} sideways wobble, bulge [{s, amp, r}] */
  function pose(T, from, to, opt) {
    opt = opt || {}; const n = Math.max(3, Math.round((to - from) / STEP) + 1), P = { x: [], y: [], nx: [], ny: [], hw: [], s: [], n, from, to };
    const wv = opt.wave, sd = opt.seed || 0;
    for (let i = 0; i < n; i++) { const s = from + (to - from) * i / (n - 1), p = at(T, s); P.x.push(p[0]); P.y.push(p[1]); P.s.push(s); }
    normals(P);
    // a boiled noodle is never quite straight: a slow small wave that fades out at the face
    for (let i = 0; i < n; i++) { const d1 = to - P.s[i], a = WAVE * Math.min(1, Math.max(0, d1 - .35) / .7) * (Math.sin(P.s[i] * 3.7 + sd) + .35 * Math.sin(P.s[i] * 7.9 + sd * 2)); P.x[i] += P.nx[i] * a; P.y[i] += P.ny[i] * a; }
    if (wv) for (let i = 0; i < n; i++) { const u = i / (n - 1), a = wv.amp * Math.pow(1 - u, wv.pow || 1) * Math.sin(wv.ph + u * (to - from) * (wv.k || 1.6)); P.x[i] += P.nx[i] * a; P.y[i] += P.ny[i] * a; }
    normals(P);
    const thin = opt.thin || 1;
    for (let i = 0; i < n; i++) {
      const s = P.s[i], d0 = s - from, d1 = to - s; let hw = W / 2 * thin * (1 + .022 * Math.sin(s * 9.3 + sd));
      if (opt.taperTail !== false) hw *= .86 + .14 * Math.min(1, d0 / .55); else hw *= 1 + PLUMP * Math.exp(-Math.pow(d0 / .52, 4));
      hw *= 1 + (opt.plump === undefined ? PLUMP : opt.plump) * Math.exp(-Math.pow(d1 / .52, 4)) - .05 * Math.exp(-Math.pow((d1 - .78) / .2, 2));
      if (opt.bulge) for (const b of opt.bulge) hw *= 1 + b.amp * Math.exp(-Math.pow((s - b.s) / (b.r || .6), 2));
      P.hw.push(hw);
    }
    P.headX = P.x[n - 1]; P.headY = P.y[n - 1]; P.hdx = -(P.ny[n - 1]); P.hdy = P.nx[n - 1]; P.tailX = P.x[0]; P.tailY = P.y[0];
    return P;
  }
  function normals(P) { const n = P.x.length; for (let i = 0; i < n; i++) { const a = Math.max(0, i - 1), b = Math.min(n - 1, i + 1); let dx = P.x[b] - P.x[a], dy = P.y[b] - P.y[a]; const d = Math.hypot(dx, dy) || 1; dx /= d; dy /= d; P.nx[i] = dy; P.ny[i] = -dx; } }
  /* Fill a strip: k = width factor, (ox, oy) = shift, round caps */
  function strip(c, P, k, ox, oy, grow) {
    const n = P.n; grow = grow || 0; c.beginPath();
    for (let i = 0; i < n; i++) { const w = P.hw[i] * k + grow; c.lineTo(P.x[i] + ox + P.nx[i] * w, P.y[i] + oy + P.ny[i] * w); }
    const hA = Math.atan2(P.ny[n - 1], P.nx[n - 1]); c.arc(P.x[n - 1] + ox, P.y[n - 1] + oy, P.hw[n - 1] * k + grow, hA, hA + Math.PI);
    for (let i = n - 1; i >= 0; i--) { const w = P.hw[i] * k + grow; c.lineTo(P.x[i] + ox - P.nx[i] * w, P.y[i] + oy - P.ny[i] * w); }
    // tail: a softly rounded, slightly blunt end
    const w0 = P.hw[0] * k + grow, bx = P.ny[0], by = -P.nx[0], e = w0 * .86, X = P.x[0] + ox, Y = P.y[0] + oy, nx = P.nx[0] * w0, ny = P.ny[0] * w0;
    c.bezierCurveTo(X - nx + bx * e * .8, Y - ny + by * e * .8, X - nx * .62 + bx * e, Y - ny * .62 + by * e, X + bx * e, Y + by * e);
    c.bezierCurveTo(X + nx * .62 + bx * e, Y + ny * .62 + by * e, X + nx + bx * e * .8, Y + ny + by * e * .8, X + nx, Y + ny);
    c.closePath(); c.fill();
  }
  /* thin line that runs along the body at side offset t (-1..1), broken where gap(s) is true */
  function along(c, P, t, w, col, ox, oy, a, b) { c.beginPath(); let on = false; for (let i = a; i < b; i++) { const x = P.x[i] + ox + P.nx[i] * P.hw[i] * t, y = P.y[i] + oy + P.ny[i] * P.hw[i] * t; if (on) c.lineTo(x, y); else { c.moveTo(x, y); on = true; } } c.lineWidth = w; c.lineCap = 'round'; c.lineJoin = 'round'; c.strokeStyle = col; c.stroke(); }
  function pattern(c, P, D) {
    const n = P.n, at = (s) => { const f = (s - P.s[0]) / (P.s[n - 1] - P.s[0]) * (n - 1); return Math.max(0, Math.min(n - 1, Math.round(f))); };
    const s0 = P.s[0], s1 = P.s[n - 1] - .55, pt = (i, t) => [P.x[i] + P.nx[i] * P.hw[i] * t, P.y[i] + P.ny[i] * P.hw[i] * t];
    c.lineCap = 'round';
    if (D.pat === 'line') { along(c, P, .30, .05, rgba(D.ink, .45), 0, 0, 2, n - 5); along(c, P, -.30, .05, rgba(D.ink, .45), 0, 0, 2, n - 5); }
    else if (D.pat === 'duo') { along(c, P, .50, .085, rgba(D.ink, .60), 0, 0, 1, n - 5); along(c, P, -.42, .085, rgba(D.ink, .60), 0, 0, 1, n - 5); }
    else if (D.pat === 'core') { along(c, P, .05, .17, rgba(D.ink, .5), 0, 0, 1, n - 5); }
    else if (D.pat === 'ridge') { for (const t of [-.6, -.22, .18, .56]) along(c, P, t, .042, rgba(D.ink, .40), 0, 0, 1, n - 5); }
    else if (D.pat !== 'plain') {
      const gap = D.pat === 'dot' ? .5 : D.pat === 'sesame' ? .36 : .27; let j = Math.ceil((s0 + .3) / gap);
      for (; j * gap < s1; j++) { const s = j * gap, r1 = Math.abs(Math.sin(j * 12.9898) * 43758.5453) % 1, r2 = Math.abs(Math.sin(j * 78.233) * 12543.123) % 1; const i = at(s);
        const t = D.pat === 'dot' ? (j & 1 ? .32 : -.32) : (r1 - .5) * 1.25, q = pt(i, t), ang = Math.atan2(P.nx[i], -P.ny[i]) + (D.pat === 'dot' ? 0 : (r2 - .5) * 2.2);
        c.save(); c.translate(q[0], q[1]); c.rotate(ang); c.fillStyle = rgba(D.ink, D.pat === 'dot' ? .72 : D.pat === 'sesame' ? .85 : .55); c.beginPath(); if (D.pat === 'dot') c.ellipse(0, 0, .095, .085, 0, 0, 7); else if (D.pat === 'sesame') c.ellipse(0, 0, .062, .034, 0, 0, 7); else c.ellipse(0, 0, .05 + r2 * .045, .032, 0, 0, 7); c.fill(); c.restore(); }
    }
  }
  function shadow(c, P, a) { a = a === undefined ? .34 : a; c.fillStyle = `rgba(60,12,8,${a * .5})`; strip(c, P, 1, .05, .12, .05); c.fillStyle = `rgba(60,12,8,${a * .6})`; strip(c, P, 1, .03, .07, .01); }
  /* One strand of the bundle: its own thin strip. t = side offset, r = half width as part of the body, a..b = first and last point. */
  function strand(P, t, r, a, b) { const Q = { x: [], y: [], nx: [], ny: [], hw: [], n: 0 }; for (let i = a; i < b; i++) { const h = P.hw[i], u = Math.min(1, (b - 1 - i) / 7), m = t * (.55 + .45 * u); Q.x.push(P.x[i] + P.nx[i] * h * m); Q.y.push(P.y[i] + P.ny[i] * h * m); Q.nx.push(P.nx[i]); Q.ny.push(P.ny[i]); Q.hw.push(h * r); } Q.n = Q.x.length; return Q; }
  function body(c, P, ci, o) {
    o = o || {}; const D = o.dough || DOUGH[ci], n = P.n, wet = mix(D.dark, env.broth, .22), core = mix(D.mid, D.light, .55), two = P.nocut, a0 = two ? 5 : 0, e = n - 5;
    const st = n - a0 < 9 ? [] : [[.60, .40, two ? a0 : 1], [-.60, .40, two ? a0 : 0], [0, .42, two ? a0 : -1]].map(q => strand(P, q[0], q[1], Math.max(0, q[2] + 0), e));
    if (P.x.length && !two && st.length) { const dx = P.x[0] - P.x[1], dy = P.y[0] - P.y[1], d = Math.hypot(dx, dy) || 1, z = st[2]; z.x.unshift(z.x[0] + dx / d * .10); z.y.unshift(z.y[0] + dy / d * .10); z.nx.unshift(z.nx[0]); z.ny.unshift(z.ny[0]); z.hw.unshift(z.hw[0]); z.n++; }   // the middle strand sticks out a little
    // wet outline round the bundle, then one soft body under the strands
    c.fillStyle = D.edge; if (st.length) for (const Q of st) strip(c, Q, 1, 0, 0, .012); part(c, P, st.length ? 4 : 0, 1, 0, 0);
    c.fillStyle = mix(env.broth, D.mid, .35); part(c, P, st.length ? 4 : 0, .92, .005, .008);
    c.fillStyle = wet; part(c, P, st.length ? 4 : 0, .87, -.006, -.01);
    // three strands, right to left so the light falls the same way on all of them
    for (const Q of st) {
      c.fillStyle = mix(D.edge, D.dark, .55); strip(c, Q, 1, .008, .012, -.012); c.fillStyle = mix(D.dark, env.broth, .12); strip(c, Q, .88, 0, 0, 0);
      c.fillStyle = mix(D.dark, D.mid, .7); strip(c, Q, .76, LX * .020, LY * .020, 0); c.fillStyle = D.mid; strip(c, Q, .60, LX * .032, LY * .032, 0); c.fillStyle = core; strip(c, Q, .36, LX * .046, LY * .046, 0);
    }
    // the plump end where the strands melt together and the face sits
    for (const at0 of two ? [0, 1] : [1]) { const H = at0 ? tip(P, Math.max(0, n - 13), n) : tip(P, 0, Math.min(n, 13), true); for (let k = 0; k < 7; k++) { const t = k / 6, w = .90 - .66 * t, sh = .30 * (1 - w) * W + .008; c.fillStyle = t < .4 ? mix(wet, D.mid, t / .4) : mix(D.mid, D.light, (t - .4) / .6 * .9); strip(c, H, w, LX * sh, LY * sh, 0); } }
    pattern(c, P, D);
    // wet sheen in short bright licks
    const g = .27 * W, ox = LX * g * .80, oy = LY * g * .80; let i = 3; const end = n - 2; let seg = 0;
    while (i < end) { const L = [7, 3, 5, 2][(seg + ci) % 4], b = Math.min(end, i + L); if (b - i > 1) along(c, P, 0, .056, 'rgba(255,255,255,.92)', ox * 1.16, oy * 1.16, i, b); i = b + 5; seg++; }
  }
  function part(c, P, a, k, ox, oy) { if (!a) return strip(c, P, k, ox, oy, 0); const Q = { x: P.x.slice(a), y: P.y.slice(a), nx: P.nx.slice(a), ny: P.ny.slice(a), hw: P.hw.slice(a) }; Q.n = Q.x.length; if (P.nocut) return strip(c, P, k, ox, oy, 0); strip(c, Q, k, ox, oy, 0); }
  /* short piece at one end, narrowing where it joins the strands */
  function tip(P, a, b, rev) { const idx = []; for (let i = a; i < b; i++) idx.push(i); if (rev) idx.reverse(); const Q = { x: [], y: [], nx: [], ny: [], hw: [] }; idx.forEach((i, k) => { const u = Math.min(1, k / 7), f = .30 + .70 * u * u * (3 - 2 * u), s = rev ? -1 : 1; Q.x.push(P.x[i]); Q.y.push(P.y[i]); Q.nx.push(P.nx[i] * s); Q.ny.push(P.ny[i] * s); Q.hw.push(P.hw[i] * f); }); Q.n = Q.x.length; return Q; }
  /* The face sits on the noodle's own round end. It always stays upright and only shifts and looks towards the way out.
     mood: idle | blink | ouch | open | happy | sleep | sweat */
  function head(c, x, y, dx, dy, ci, o) {
    o = o || {}; const D = o.dough || DOUGH[ci], z = (o.scale || 1), mood = o.mood || 'idle', dark = ci === 3 && !o.dough, ln = dark ? '#fff3e0' : mix(D.edge, '#1c0a18', .62), R = W / 2 * (1 + PLUMP);
    c.save(); c.translate(x + dx * R * .10, y + dy * R * .20 - R * .04); c.scale(z, z); if (o.sq) { const a = Math.atan2(dy, dx); c.rotate(a); c.scale(1 + o.sq, 1 - o.sq * .7); c.rotate(-a); } c.lineCap = c.lineJoin = 'round';
    const ex = R * .41, ey = -R * .10, er = R * .30, lx = dx * er * .34, ly = dy * er * .34 + ((o.look && o.look[0]) || 0) * er * .3;
    for (const s of [-1, 1]) { // cheeks like a steamed dumpling
      c.fillStyle = dark ? 'rgba(255,140,160,.62)' : 'rgba(255,84,84,.42)'; c.beginPath(); c.ellipse(s * ex * 1.40 + dx * R * .06, ey + R * .42, R * .19, R * .13, 0, 0, 7); c.fill();
      c.save(); c.translate(s * ex, ey);
      if (mood === 'idle' || mood === 'open' || mood === 'sweat') {
        c.fillStyle = ln; c.beginPath(); c.arc(0, 0, er * 1.14, 0, 7); c.fill(); c.fillStyle = '#fffdf8'; c.beginPath(); c.arc(0, 0, er * .98, 0, 7); c.fill();
        const pr = er * (mood === 'sweat' ? .50 : .70); c.fillStyle = '#24101f'; c.beginPath(); c.arc(lx, ly, pr, 0, 7); c.fill(); c.fillStyle = '#fff'; c.beginPath(); c.arc(lx - pr * .30, ly - pr * .36, pr * .38, 0, 7); c.fill();
      } else { c.strokeStyle = ln; c.lineWidth = R * .13; c.beginPath(); if (mood === 'ouch') { c.moveTo(-s * er * -.6, -er * .6); c.lineTo(-s * er * .55, 0); c.lineTo(-s * er * -.6, er * .6); } else if (mood === 'happy') c.arc(0, er * .35, er * .75, Math.PI * 1.12, Math.PI * 1.88); else c.arc(0, -er * .35, er * .75, Math.PI * .12, Math.PI * .88); c.stroke(); }
      c.restore();
    }
    const my = ey + R * .47; if (mood === 'open' || mood === 'ouch') { c.fillStyle = dark ? '#fff3e0' : mix(D.edge, '#3a0814', .6); c.beginPath(); c.ellipse(0, my + R * .03, R * .11, R * (mood === 'open' ? .15 : .10), 0, 0, 7); c.fill(); if (mood === 'open') { c.fillStyle = '#ff7d8e'; c.beginPath(); c.ellipse(0, my + R * .10, R * .07, R * .055, 0, 0, 7); c.fill(); } }
    else { c.strokeStyle = ln; c.lineWidth = R * .085; c.beginPath(); if (mood === 'sweat') { c.moveTo(-R * .12, my + R * .03); c.quadraticCurveTo(-R * .04, my - R * .06, 0, my + R * .02); c.quadraticCurveTo(R * .04, my + R * .09, R * .12, my); } else c.arc(0, my - R * .07, R * .12, .35, Math.PI - .35); c.stroke(); }
    c.restore();
  }
  return { env, PLUMP, W, DOUGH, STEP, track, even, at, pose, strip, along, shadow, body, head, mix, rgba };
})();
if (typeof module === 'object') module.exports = Noodle;
