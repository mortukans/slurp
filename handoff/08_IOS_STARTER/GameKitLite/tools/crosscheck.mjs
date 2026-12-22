// node tools/crosscheck.mjs
// 1. Runs the shared ad-rule cases against the JavaScript port.
// 2. Prints the mulberry32 values that SeededRandomTests.swift expects, and checks that the test file contains them.
// 3. Checks that the defaults in the Swift files, in remote_config.json and in the port are the same.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import * as P from './adpacer.mjs';

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const read = (p) => fs.readFileSync(path.join(root, p), 'utf8');
let failed = 0;
const check = (ok, text) => { if (!ok) { failed++; console.log('FAIL', text); } };

// 1. Ad rules
const { cases } = JSON.parse(read('Tests/adpacer_cases.json'));
const seen = new Set();
for (const c of cases) {
  const rules = { ...P.STANDARD_RULES, ...(c.rules || {}) };
  const ctx = { progressLevel: c.level ?? 1, now: c.now ?? 0, isPass: !!c.isPass, hasRemoveAds: !!c.hasRemoveAds };
  const at = (ago) => (ago === undefined ? null : ctx.now - ago);
  const h = {
    lastInterstitialAt: at(c.lastInterstitialAgo), lastAppOpenAt: at(c.lastAppOpenAgo),
    lastRewardedAt: at(c.lastRewardedAgo), playedSinceLastFullScreenAd: c.played ?? true,
  };
  let got;
  if (c.kind === 'interstitial') got = P.interstitial(c.trigger, ctx, h, rules);
  else if (c.kind === 'appOpen') got = P.appOpen(c.away, c.day, ctx, h, rules);
  else if (c.kind === 'banner') got = P.banner(ctx, rules);
  else if (c.kind === 'rewarded') got = P.rewarded(rules);
  else if (c.kind === 'endlessContinue') got = P.endlessContinue(c.used, rules);
  else if (c.kind === 'bannerSpace') got = { show: P.reservesBannerSpace(ctx.isPass, ctx.hasRemoveAds), reason: 'hidden' };
  else throw new Error('unknown kind ' + c.kind);
  const answer = got.show ? 'show' : got.reason;
  seen.add(answer);
  check(answer === c.expect, `${c.rule}: expected ${c.expect}, got ${answer}`);
}
const pacer = read('Sources/Core/AdPacer.swift');
const reasons = pacer.match(/enum AdSkipReason[^{]*\{([^}]*)\}/)[1].match(/case (\w+)/g).map((s) => s.slice(5));
for (const r of reasons) check(seen.has(r), `no case covers the skip reason "${r}"`);
console.log(`ad rules: ${cases.length} cases, ${reasons.length} skip reasons covered`);

// A whole evening of play, simulated: no two ads closer than the rules allow.
{
  const rng = P.mulberry32(7); const rules = P.STANDARD_RULES;
  let ads = 0, ends = 0;
  for (let run = 0; run < 200; run++) {
    let now = 1e6, h = { playedSinceLastFullScreenAd: true }, last = null, lastReward = null;
    for (let level = 1; level <= 60; level++) {
      h.playedSinceLastFullScreenAd = true;
      now += 5 + rng() * 90;
      if (rng() < 0.15) { h.lastRewardedAt = now; lastReward = now; h.playedSinceLastFullScreenAd = false; now += rng() * 50; h.playedSinceLastFullScreenAd = true; }
      ends++;
      const d = P.interstitial(rng() < 0.7 ? 'levelWon' : 'levelFailed', { progressLevel: level, now }, h, rules);
      if (d.show) {
        ads++;
        check(level >= 4, 'simulated ad before level 4');
        if (last !== null) check(now - last >= (level >= 15 ? 40 : 60), 'simulated ads too close');
        if (lastReward !== null) check(now - lastReward >= 60, 'simulated ad too soon after rewarded');
        h.lastInterstitialAt = now; last = now; h.playedSinceLastFullScreenAd = false;
      }
    }
  }
  console.log(`simulation: ${ends} level ends, ${ads} interstitials, no rule broken`);
}

// 2. mulberry32
const uint = (rng) => rng() * 4294967296;
const vectors = {};
for (const seed of [0, 1, 42, 20261222, 0xFFFFFFFF]) {
  const rng = P.mulberry32(seed);
  vectors[seed] = Array.from({ length: 5 }, () => uint(rng));
}
const shuffled = P.shuffle([1, 2, 3, 4, 5, 6, 7, 8, 9, 10], P.mulberry32(20261222));
const r = P.mulberry32(42); const ints = Array.from({ length: 10 }, () => Math.floor(r() * 6));
let sum = 0; { const g = P.mulberry32(123); let x = 0; for (let i = 0; i < 100000; i++) x = (Math.imul(x, 31) + (uint(g) >>> 0)) >>> 0; sum = x; }
console.log('mulberry32', JSON.stringify(vectors), 'shuffle', JSON.stringify(shuffled), 'ints', JSON.stringify(ints), 'hash', sum);
const testFile = path.join(root, 'Tests/SeededRandomTests.swift');
if (fs.existsSync(testFile)) {
  const t = fs.readFileSync(testFile, 'utf8').replace(/_/g, '');
  for (const [seed, list] of Object.entries(vectors)) check(t.includes(list.join(', ')), `values for seed ${seed} differ in SeededRandomTests.swift`);
  check(t.includes(shuffled.join(', ')), 'shuffle differs in the test file');
  check(t.includes(ints.join(', ')), 'ints differ in the test file');
  check(t.includes(String(sum)), 'hash differs in the test file');
}

// The Swift arithmetic, written with BigInt and explicit 32-bit wrapping, must give the same stream.
{
  const M = 0xFFFFFFFFn; const mul = (a, b) => (a * b) & M; const add = (a, b) => (a + b) & M;
  for (const seed of [0, 1, 42, 20261222, 0xFFFFFFFF, 0x80000000]) {
    let state = BigInt(seed); const js = P.mulberry32(seed);
    for (let i = 0; i < 20000; i++) {
      state = add(state, 0x6D2B79F5n); const a = state;
      let t = mul(a ^ (a >> 15n), 1n | a);
      const mixed = mul(t ^ (t >> 7n), 61n | t);
      t = add(t, mixed) ^ t;
      const got = t ^ (t >> 14n);
      if (Number(got) !== uint(js)) { check(false, `Swift formula differs, seed ${seed}, step ${i}`); break; }
    }
  }
  console.log('Swift formula in 32-bit BigInt: same as JavaScript for 6 seeds x 20000 values');
}

// 3. Defaults
const parseDefaults = (source, name) => {
  const body = source.split(`struct ${name}`)[1].split('\n}')[0].split('func sanitised')[0];
  const out = {};
  for (const m of body.matchAll(/var (\w+): [^=\n]+ = ([^\n/]+)/g)) {
    out[m[1]] = m[2].trim().startsWith('[') ? JSON.parse(m[2]) : m[2].includes('(') ? undefined : JSON.parse(m[2].trim().replace(/_/g, ''));
  }
  return out;
};
const config = JSON.parse(read('Template/Resources/remote_config.json'));
const same = (a, b, what) => {
  for (const k of new Set([...Object.keys(a), ...Object.keys(b)])) check(JSON.stringify(a[k]) === JSON.stringify(b[k]), `${what}.${k}: ${JSON.stringify(a[k])} vs ${JSON.stringify(b[k])}`);
};
const rc = read('Sources/Core/RemoteConfig.swift');
same(parseDefaults(read('Sources/Core/AdRules.swift'), 'AdRules'), config.ads, 'ads');
same(config.ads, P.STANDARD_RULES, 'port');
same(parseDefaults(rc, 'EconomyRules'), config.economy, 'economy');
same(parseDefaults(rc, 'ReminderRules'), config.reminders, 'reminders');
same(parseDefaults(rc, 'ReviewRules'), config.review, 'review');
console.log('defaults: Swift, remote_config.json and the port compared');

console.log(failed ? `${failed} FAILED` : 'ALL GOOD');
process.exit(failed ? 1 : 0);
