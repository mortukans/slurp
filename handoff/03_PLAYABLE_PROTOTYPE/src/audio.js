/* Plays the files from shared/audio/slurp (packed into the page by build.js). A small synth covers events that have no file yet. */
const Sound = (function () {
  let ctx = null, master, musicGain, noiseBuf, on = true, music = true, timer = null, log = [];
  function init() { if (ctx) return ctx; try { ctx = new (window.AudioContext || window.webkitAudioContext)(); master = ctx.createGain(); master.gain.value = .5; master.connect(ctx.destination); musicGain = ctx.createGain(); musicGain.gain.value = .10; musicGain.connect(ctx.destination); noiseBuf = ctx.createBuffer(1, ctx.sampleRate, ctx.sampleRate); const d = noiseBuf.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1; } catch (e) { ctx = null; } return ctx; }
  function tone(f, t, d, v, type, f2, out) { const o = ctx.createOscillator(), g = ctx.createGain(); o.type = type || 'sine'; o.frequency.setValueAtTime(f, t); if (f2) o.frequency.exponentialRampToValueAtTime(f2, t + d); g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(v, t + .008); g.gain.exponentialRampToValueAtTime(.0008, t + d); o.connect(g); g.connect(out || master); o.start(t); o.stop(t + d + .02); }
  function hiss(t, d, v, f1, f2, q, trem) { const s = ctx.createBufferSource(), b = ctx.createBiquadFilter(), g = ctx.createGain(); s.buffer = noiseBuf; s.loop = true; b.type = 'bandpass'; b.Q.value = q || 4; b.frequency.setValueAtTime(f1, t); b.frequency.exponentialRampToValueAtTime(f2, t + d); g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(v, t + .03); g.gain.setValueAtTime(v, t + d * .7); g.gain.exponentialRampToValueAtTime(.0008, t + d); s.connect(b); b.connect(g); if (trem) { const l = ctx.createOscillator(), a = ctx.createGain(); l.frequency.value = trem; a.gain.value = v * .5; l.connect(a); a.connect(g.gain); l.start(t); l.stop(t + d); } g.connect(master); s.start(t); s.stop(t + d + .02); }
  const S = {
    button: t => { tone(420, t, .07, .22, 'triangle', 640); }, popup: t => { tone(300, t, .16, .2, 'sine', 620); },
    coin: t => { tone(1180, t, .10, .13, 'triangle'); tone(1760, t + .06, .22, .13, 'triangle'); },
    slurp_short: (t, p) => { hiss(t, .26, .55, 500 * p, 2600 * p, 5, 38); tone(190 * p, t, .24, .16, 'sine', 620 * p); tone(900 * p, t + .25, .07, .22, 'sine', 380 * p); },
    slurp_long: (t, p) => { hiss(t, .48, .6, 380 * p, 3000 * p, 5, 30); tone(150 * p, t, .44, .17, 'sine', 700 * p); tone(980 * p, t + .46, .08, .26, 'sine', 340 * p); },
    bonk: t => { tone(210, t, .16, .5, 'sine', 80); tone(680, t, .06, .18, 'square', 300); tone(1240, t + .07, .18, .08, 'triangle'); tone(1560, t + .13, .18, .06, 'triangle'); },
    ice_crack: t => { hiss(t, .10, .5, 5200, 2600, 2); tone(2400, t, .09, .12, 'triangle', 1500); tone(3100, t + .04, .14, .08, 'triangle'); },
    topping_pop: t => { tone(300, t, .12, .34, 'sine', 980); tone(1300, t + .08, .1, .1, 'triangle'); }, broth_drop: t => { tone(900, t, .09, .15, 'sine', 1500); tone(700, t + .07, .08, .10, 'sine', 1250); },
    cloche_lift: t => { [1320, 1980, 2640].forEach((f, i) => tone(f, t + i * .03, .7, .09, 'sine')); }, burn: t => { hiss(t, .4, .5, 3000, 700, 1.5); tone(240, t, .3, .2, 'sawtooth', 90); },
    hint: t => { tone(880, t, .14, .15, 'triangle'); tone(1320, t + .1, .25, .15, 'triangle'); }, unlock: t => { [523, 659, 784, 1047].forEach((f, i) => tone(f, t + i * .08, .3, .16, 'triangle')); },
    win: t => { [523, 659, 784, 1047, 1319].forEach((f, i) => { tone(f, t + i * .09, .5, .16, 'triangle'); tone(f / 2, t + i * .09, .4, .1, 'sine'); }); }, fail: t => { [392, 349, 311, 233].forEach((f, i) => tone(f, t + i * .16, .32, .18, 'triangle')); },
    star1: t => { tone(784, t, .35, .2, 'triangle'); }, star2: t => { tone(988, t, .35, .2, 'triangle'); }, star3: t => { tone(1175, t, .5, .2, 'triangle'); tone(1568, t + .06, .5, .14, 'triangle'); }
  };
  const SC = [523, 587, 659, 784, 880]; for (let i = 0; i < 5; i++) S['combo' + (i + 1)] = t => { tone(SC[i], t, .22, .13, 'triangle'); tone(SC[i] * 1.5, t + .05, .24, .09, 'triangle'); };
  /* ---- real files ---- */
  const FILES = window.SND || {}, buf = {}, last = {}; let loaded = false, loop = null;
  function decode(uri) { const b = atob(uri), a = new Uint8Array(b.length); for (let i = 0; i < b.length; i++) a[i] = b.charCodeAt(i); return new Promise((ok, no) => ctx.decodeAudioData(a.buffer, ok, no)); }
  function loadAll() { if (loaded || !ctx) return; loaded = true; for (const n in FILES) decode(FILES[n].d).then(x => { buf[n] = x; if (n === 'music_loop') startMusic(); }).catch(() => { }); }
  function startMusic() { if (!buf.music_loop || loop) return; loop = ctx.createBufferSource(); loop.buffer = buf.music_loop; loop.loop = true; loop.connect(musicGain); musicGain.gain.value = music ? .38 : 0; loop.start(); if (timer) clearInterval(timer); timer = 1; }
  const NOPITCH = /^(combo|star|coin|win|fail|unlock|hint)/;
  function file(n, p) { let v = Object.keys(buf).filter(k => k.replace(/_\d+$/, '') === n && k !== n); if (!v.length) v = buf[n] ? [n] : []; if (!v.length) return false; let k = v[(Math.random() * v.length) | 0]; if (v.length > 1 && k === last[n]) k = v[(v.indexOf(k) + 1) % v.length]; last[n] = k; const s = ctx.createBufferSource(), g = ctx.createGain(); s.buffer = buf[k]; if (!NOPITCH.test(n)) s.playbackRate.value = p * (.97 + Math.random() * .06); g.gain.value = (FILES[k].v || .8) * 1.6; s.connect(g); g.connect(master); s.start(); return true; }
  function play(n, p) { log.push(n); if (log.length > 60) log.shift(); if (!on || !init()) return; if (ctx.state === 'suspended') ctx.resume(); if (file(n, p || 1) || !S[n]) return; try { S[n](ctx.currentTime + .001, p || 1); } catch (e) { } }
  /* music_loop: a soft plucked tune, only a stand-in */
  const TUNE = [0, 4, 7, 9, 7, 4, 2, 4, 0, 2, 4, 7, 4, 2, -3, 0], BASS = [0, 0, -3, -3, 5, 5, 7, 7]; let step = 0;
  function tick() { if (!music || !ctx || ctx.state !== 'running' || document.hidden) return; const t = ctx.currentTime + .05, n = TUNE[step % 16]; if (step % 4 !== 3) tone(392 * Math.pow(2, n / 12), t, .5, .5, 'triangle', 0, musicGain); if (step % 2 === 0) tone(98 * Math.pow(2, BASS[(step / 2 | 0) % 8] / 12), t, .6, .7, 'sine', 0, musicGain); step++; }
  function unlock() { if (init() && ctx.state === 'suspended') ctx.resume(); loadAll(); if (!timer && ctx) timer = setInterval(tick, 290); }
  return { play, unlock, set: (a, m) => { on = a; music = m; if (musicGain) musicGain.gain.value = m ? (loop ? .38 : .10) : 0; }, hush: v => { if (musicGain && loop) musicGain.gain.value = v || !music ? 0 : .38; }, log };
})();
