// Line-by-line JavaScript port of Sources/Core/AdPacer.swift and AdRules.swift.
// Used by crosscheck.mjs. A web prototype may import it too, so both follow the same money rules.

export const STANDARD_RULES = {
  interstitialsEnabled: true, bannersEnabled: true, appOpenEnabled: true, rewardedEnabled: true,
  firstAdLevel: 4, minGapSeconds: 60, denseFromLevel: 15, denseMinGapSeconds: 40,
  afterRewardedGapSeconds: 60, bannerFromLevel: 6, appOpenAwaySeconds: 14400, appOpenFromDay: 2,
  endlessContinuesPerRun: 1, endlessRunsCountAsLevels: true,
};

const skip = (reason) => ({ show: false, reason });
const SHOW = { show: true, reason: null };
const has = (x) => x !== undefined && x !== null;

export function lastFullScreenAt(h) {
  const times = [h.lastInterstitialAt, h.lastAppOpenAt, h.lastRewardedAt].filter(has);
  return times.length ? Math.max(...times) : null;
}

export function requiredGap(progressLevel, rules) {
  return progressLevel >= rules.denseFromLevel ? rules.denseMinGapSeconds : rules.minGapSeconds;
}

function commonBlock(c, enabled, rules) {
  if (c.isPass) return 'pass';
  if (c.hasRemoveAds) return 'removeAds';
  if (!enabled) return 'disabledRemotely';
  if (c.progressLevel < rules.firstAdLevel) return 'goodwillLevels';
  return null;
}

function spacingBlock(c, h, rules) {
  if (h.playedSinceLastFullScreenAd === false) return 'twoInARow';
  if (has(h.lastRewardedAt) && c.now - h.lastRewardedAt < rules.afterRewardedGapSeconds) return 'afterRewarded';
  const last = lastFullScreenAt(h);
  if (last !== null && c.now - last < requiredGap(c.progressLevel, rules)) return 'tooSoon';
  return null;
}

export function interstitial(trigger, c, h, rules) {
  switch (trigger) {
    case 'midLevel': return skip('midLevel');
    case 'appLaunch': return skip('appLaunch');
    case 'levelRevived': return skip('levelContinues');
    case 'levelWon': case 'levelFailed': case 'endlessGameOver': break;
    default: throw new Error('unknown trigger ' + trigger);
  }
  const a = commonBlock(c, rules.interstitialsEnabled, rules); if (a) return skip(a);
  const b = spacingBlock(c, h, rules); if (b) return skip(b);
  return SHOW;
}

export function appOpen(awaySeconds, dayNumber, c, h, rules) {
  if (!has(awaySeconds)) return skip('appLaunch');
  const a = commonBlock(c, rules.appOpenEnabled, rules); if (a) return skip(a);
  if (dayNumber < rules.appOpenFromDay) return skip('tooEarlyInLife');
  if (awaySeconds < rules.appOpenAwaySeconds) return skip('notAwayLongEnough');
  const b = spacingBlock(c, h, rules); if (b) return skip(b);
  return SHOW;
}

export function banner(c, rules) {
  if (c.isPass) return skip('pass');
  if (c.hasRemoveAds) return skip('removeAds');
  if (!rules.bannersEnabled) return skip('disabledRemotely');
  if (c.progressLevel < rules.bannerFromLevel) return skip('belowBannerLevel');
  return SHOW;
}

export const reservesBannerSpace = (isPass, hasRemoveAds) => !isPass && !hasRemoveAds;

export const rewarded = (rules) => (rules.rewardedEnabled ? SHOW : skip('disabledRemotely'));

export function endlessContinue(usedThisRun, rules) {
  if (!rules.rewardedEnabled) return skip('disabledRemotely');
  if (usedThisRun >= rules.endlessContinuesPerRun) return skip('continueLimit');
  return SHOW;
}

export function mulberry32(a) {
  return function () {
    a |= 0; a = a + 0x6D2B79F5 | 0;
    let t = Math.imul(a ^ a >>> 15, 1 | a);
    t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t;
    return ((t ^ t >>> 14) >>> 0) / 4294967296;
  };
}

export function shuffle(items, rng) {
  for (let i = items.length - 1; i > 0; i--) {
    const j = Math.floor(rng() * (i + 1));
    [items[i], items[j]] = [items[j], items[i]];
  }
  return items;
}
