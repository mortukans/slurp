/* SLURP rules engine. Pure functions, no drawing, no timers, no randomness.
   Ported line by line to Swift later, so it uses only arrays, integers and simple loops.
   Cells are numbered y*w+x. Directions: 0 up, 1 right, 2 down, 3 left. */
(function (root, make) {
  if (typeof module === 'object' && module.exports) module.exports = make();
  else root.SlurpEngine = make();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const DX = [0, 1, 0, -1], DY = [-1, 0, 1, 0];
  const MAX_HEARTS = 3;

  /* Turn a level from levels.json into lookup tables. Never changes during play. */
  function compile(level) {
    const w = level.w, h = level.h, n = level.noodles.length;
    const mask = new Uint8Array(w * h);
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) mask[y * w + x] = level.mask[y][x] === '1' ? 1 : 0;
    const rays = [];
    for (let i = 0; i < n; i++) {
      const q = level.noodles[i], p = q.path;
      const list = [rayFrom(w, h, p[0], q.dir)];
      if (q.dir2 !== undefined) list.push(rayFrom(w, h, p[p.length - 1], q.dir2));
      rays.push(list);
    }
    const owner = new Int16Array(w * h);                       // 0 nothing, i+1 noodle, -(t+1) topping
    for (let i = 0; i < n; i++) for (const c of level.noodles[i].path) owner[c] = i + 1;
    const toppings = level.toppings || [], cloches = level.cloches || [];
    for (let t = 0; t < toppings.length; t++) for (const c of toppings[t].cells) owner[c] = -(t + 1);
    const lidOf = new Int16Array(w * h);                       // 0 nothing, k+1 covered by cloche k
    for (let k = 0; k < cloches.length; k++) for (const c of cloches[k].cells) lidOf[c] = k + 1;
    const partner = new Int16Array(n).fill(-1);
    for (let i = 0; i < n; i++) if (level.noodles[i].tie !== undefined)
      for (let j = 0; j < n; j++) if (j !== i && level.noodles[j].tie === level.noodles[i].tie) partner[i] = j;
    const under = new Int16Array(n).fill(-1);                  // noodle lies under cloche k
    for (let i = 0; i < n; i++) if (lidOf[level.noodles[i].path[0]]) under[i] = lidOf[level.noodles[i].path[0]] - 1;
    const topGuards = toppings.map(t => touching(w, h, t.cells, owner));
    const lidGuards = cloches.map((c, k) => touching(w, h, c.cells, owner).filter(i => under[i] !== k));
    return { level, w, h, n, mask, rays, owner, lidOf, partner, under, topGuards, lidGuards };
  }
  /* Cells straight ahead of a head, nearest first, to the edge of the grid. */
  function rayFrom(w, h, cell, dir) {
    const out = []; let x = cell % w + DX[dir], y = ((cell / w) | 0) + DY[dir];
    while (x >= 0 && y >= 0 && x < w && y < h) { out.push(y * w + x); x += DX[dir]; y += DY[dir]; }
    return out;
  }
  /* Noodles that share an edge with any of these cells. */
  function touching(w, h, cells, owner) {
    const seen = [];
    for (const c of cells) for (let d = 0; d < 4; d++) {
      const x = c % w + DX[d], y = ((c / w) | 0) + DY[d];
      if (x < 0 || y < 0 || x >= w || y >= h) continue;
      const o = owner[y * w + x];
      if (o > 0 && seen.indexOf(o - 1) < 0) seen.push(o - 1);
    }
    return seen;
  }

  function start(L, hearts) {
    return {
      alive: new Array(L.n).fill(1), left: L.n, out: 0,
      top: L.topGuards.map(() => 1), lid: L.lidGuards.map(() => 1),
      cool: new Array(L.n).fill(0), loose: new Array(L.n).fill(0),
      hearts: hearts === undefined ? MAX_HEARTS : hearts, mistakes: 0, status: 'play'
    };
  }
  function clone(s) {
    return { alive: s.alive.slice(), left: s.left, out: s.out, top: s.top.slice(), lid: s.lid.slice(), cool: s.cool.slice(),
      loose: s.loose.slice(), hearts: s.hearts, mistakes: s.mistakes, status: s.status };
  }

  /* First thing in the way of noodle i leaving by this end, or null when the way is clear.
     Result: {kind:'noodle'|'topping'|'cloche', id, cell, steps} where steps = free cells before it. */
  function blocker(L, s, i, end) {
    const ray = L.rays[i][end];
    for (let k = 0; k < ray.length; k++) {
      const c = ray[k], lid = L.lidOf[c], o = L.owner[c];
      if (lid && s.lid[lid - 1] && L.under[i] !== lid - 1) return { kind: 'cloche', id: lid - 1, cell: c, steps: k };
      if (o > 0 && s.alive[o - 1]) return { kind: 'noodle', id: o - 1, cell: c, steps: k };
      if (o < 0 && s.top[-o - 1]) return { kind: 'topping', id: -o - 1, cell: c, steps: k };
    }
    return null;
  }
  function frozen(L, s, i) { const n = L.level.noodles[i]; return !!n.ice && s.out < n.ice; }
  function covered(L, s, i) { return L.under[i] >= 0 && s.lid[L.under[i]] === 1; }
  function partnerOf(L, s, i) { const j = L.partner[i]; return j >= 0 && s.alive[j] && !s.loose[i] ? j : -1; }

  /* Which end would this noodle leave by? -1 when it cannot leave now. `prefer` is the tapped end. */
  function exitEnd(L, s, i, prefer) {
    if (!s.alive[i] || frozen(L, s, i) || covered(L, s, i)) return -1;
    const ends = L.rays[i].length, first = prefer && ends > 1 ? 1 : 0;
    let e = -1;
    if (!blocker(L, s, i, first)) e = first;
    else if (ends > 1 && !blocker(L, s, i, 1 - first)) e = 1 - first;
    if (e < 0) return -1;
    const j = partnerOf(L, s, i);
    if (j >= 0 && blocker(L, s, j, 0)) return -1;
    return e;
  }
  function freeList(L, s) {
    const out = [];
    for (let i = 0; i < L.n; i++) if (exitEnd(L, s, i, 0) >= 0) out.push(i);
    return out;
  }

  /* The only move of the game. Returns a new state and the list of things that happened, in order. */
  function tap(L, s0, i, end) {
    end = end || 0;
    if (s0.status !== 'play' || !s0.alive[i]) return { state: s0, events: [] };
    if (covered(L, s0, i)) return { state: s0, events: [{ type: 'covered', i, cloche: L.under[i] }] };
    if (frozen(L, s0, i)) return { state: s0, events: [{ type: 'frozen', i, left: L.level.noodles[i].ice - s0.out }] };
    const s = clone(s0), ev = [], e = exitEnd(L, s, i, end);
    if (e < 0) {
      let who = i, b = blocker(L, s, i, L.rays[i].length > 1 ? end : 0), usedEnd = L.rays[i].length > 1 ? end : 0;
      if (!b) { who = L.partner[i]; b = blocker(L, s, who, 0); usedEnd = 0; }   // the tied partner is the one that is stuck
      ev.push({ type: 'bonk', i, who, end: usedEnd, by: b.kind, id: b.id, cell: b.cell, steps: b.steps });
      s.mistakes++;
      if (!L.level.safe) s.hearts--;
      if (s.hearts <= 0) { s.status = 'lost'; ev.push({ type: 'lost' }); }
      return { state: s, events: ev };
    }
    const j = partnerOf(L, s, i);
    leave(s, i); ev.push({ type: 'slurp', i, end: e });
    if (j >= 0) { leave(s, j); ev.push({ type: 'slurp', i: j, end: 0, with: i }); }
    settle(L, s, ev);
    return { state: s, events: ev };
  }
  /* Chopsticks booster: lift any visible noodle out, blocked or frozen. A tied partner stays and is untied. */
  function pluck(L, s0, i) {
    if (s0.status !== 'play' || !s0.alive[i] || covered(L, s0, i)) return { state: s0, events: [] };
    const s = clone(s0), ev = [{ type: 'pluck', i }], j = partnerOf(L, s, i);
    if (j >= 0) s.loose[j] = 1;
    leave(s, i); settle(L, s, ev);
    return { state: s, events: ev };
  }
  function leave(s, i) { s.alive[i] = 0; s.left--; s.out++; }
  /* After noodles leave: toppings pop, cloches lift, ice thaws, pepper noodles burn, then win or lose. */
  function settle(L, s, ev) {
    const N = L.level.noodles, before = s.out - ev.length;
    for (let t = 0; t < s.top.length; t++) if (s.top[t] && !anyAlive(s, L.topGuards[t])) { s.top[t] = 0; ev.push({ type: 'pop', topping: t }); }
    for (let k = 0; k < s.lid.length; k++) if (s.lid[k] && !anyAlive(s, L.lidGuards[k])) { s.lid[k] = 0; ev.push({ type: 'lift', cloche: k }); }
    for (let i = 0; i < L.n; i++) if (s.alive[i] && N[i].ice && s.out >= N[i].ice && before < N[i].ice) ev.push({ type: 'thaw', i });
    for (let i = 0; i < L.n; i++) if (s.alive[i] && N[i].hot && !s.cool[i] && s.out >= N[i].hot) {
      s.cool[i] = 1; s.mistakes++; if (!L.level.safe) s.hearts--; ev.push({ type: 'burn', i });
    }
    if (s.left === 0) { s.status = 'won'; ev.push({ type: 'won' }); }
    else if (s.hearts <= 0) { s.hearts = 0; s.status = 'lost'; ev.push({ type: 'lost' }); }
  }
  function anyAlive(s, list) { for (const i of list) if (s.alive[i]) return true; return false; }
  function revive(s0, hearts) { const s = clone(s0); s.hearts = hearts || 2; s.status = 'play'; return s; }
  function stars(s) { return s.mistakes === 0 ? 3 : s.mistakes === 1 ? 2 : 1; }

  /* Everything that has to go before noodle i can leave (used by the solver and by hints). */
  function needs(L, s, i, seen) {
    seen = seen || new Set(); if (seen.has(i)) return seen; seen.add(i);
    if (covered(L, s, i)) for (const g of L.lidGuards[L.under[i]]) if (s.alive[g]) needs(L, s, g, seen);
    const j = partnerOf(L, s, i); if (j >= 0) needs(L, s, j, seen);
    let best = null;
    for (let e = 0; e < L.rays[i].length; e++) {
      const list = [];
      for (const c of L.rays[i][e]) {
        const lid = L.lidOf[c], o = L.owner[c];
        if (lid && s.lid[lid - 1] && L.under[i] !== lid - 1) for (const g of L.lidGuards[lid - 1]) if (s.alive[g]) list.push(g);
        if (o > 0 && s.alive[o - 1]) list.push(o - 1);
        if (o < 0 && s.top[-o - 1]) for (const g of L.topGuards[-o - 1]) if (s.alive[g]) list.push(g);
      }
      if (!best || list.length < best.length) best = list;
    }
    for (const g of best) needs(L, s, g, seen);
    return seen;
  }
  /* Best next move, or null. Pepper noodles with the shortest fuse come first. */
  function hint(L, s) {
    const free = freeList(L, s); if (!free.length) return null;
    const N = L.level.noodles; let hot = -1;
    for (let i = 0; i < L.n; i++) if (s.alive[i] && N[i].hot && !s.cool[i] && (hot < 0 || N[i].hot < N[hot].hot)) hot = i;
    let pick = -1;
    if (hot >= 0) { const need = needs(L, s, hot); for (const i of free) if (need.has(i)) { pick = i; break; } }
    if (pick < 0) { // otherwise the one that opens the most: count noodles that have a cell of i in their way
      let best = -1;
      for (const i of free) {
        let v = 0; for (let j = 0; j < L.n; j++) if (s.alive[j] && j !== i) for (const r of L.rays[j]) for (const c of r) if (L.owner[c] === i + 1) { v++; break; }
        if (v > best) { best = v; pick = i; }
      }
    }
    return { i: pick, end: exitEnd(L, s, pick, 0) };
  }
  /* Full solution with no mistakes, or null. Leaving noodles never block anything, so a free noodle stays free:
     the order only matters for pepper noodles, and hint() handles those first. */
  function solve(L, s0) {
    let s = s0 || start(L); const moves = [], m0 = s.mistakes;
    while (s.status === 'play') {
      const m = hint(L, s); if (!m) return null;
      s = tap(L, s, m.i, m.end).state; moves.push(m);
      if (s.mistakes > m0) return null;
    }
    return s.status === 'won' ? moves : null;
  }
  return { DX, DY, MAX_HEARTS, compile, rayFrom, start, clone, blocker, frozen, covered, partnerOf, exitEnd, freeList, tap, pluck, revive, stars, needs, hint, solve };
});
