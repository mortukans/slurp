/* Ad pacing. The rules are a copy of shared/swift/GameKitLite/tools/adpacer.mjs, so prototype and app decide the same way. */
const AdPacer = (function () {
const STANDARD_RULES = {
  interstitialsEnabled: true, bannersEnabled: true, appOpenEnabled: true, rewardedEnabled: true,
  firstAdLevel: 4, minGapSeconds: 60, denseFromLevel: 15, denseMinGapSeconds: 40,
  afterRewardedGapSeconds: 60, bannerFromLevel: 6, appOpenAwaySeconds: 14400, appOpenFromDay: 2,
  endlessContinuesPerRun: 1, endlessRunsCountAsLevels: true,
};

const skip = (reason) => ({ show: false, reason });
const SHOW = { show: true, reason: null };
const has = (x) => x !== undefined && x !== null;

function lastFullScreenAt(h) {
  const times = [h.lastInterstitialAt, h.lastAppOpenAt, h.lastRewardedAt].filter(has);
  return times.length ? Math.max(...times) : null;
}

function requiredGap(progressLevel, rules) {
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

function interstitial(trigger, c, h, rules) {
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

function appOpen(awaySeconds, dayNumber, c, h, rules) {
  if (!has(awaySeconds)) return skip('appLaunch');
  const a = commonBlock(c, rules.appOpenEnabled, rules); if (a) return skip(a);
  if (dayNumber < rules.appOpenFromDay) return skip('tooEarlyInLife');
  if (awaySeconds < rules.appOpenAwaySeconds) return skip('notAwayLongEnough');
  const b = spacingBlock(c, h, rules); if (b) return skip(b);
  return SHOW;
}

function banner(c, rules) {
  if (c.isPass) return skip('pass');
  if (c.hasRemoveAds) return skip('removeAds');
  if (!rules.bannersEnabled) return skip('disabledRemotely');
  if (c.progressLevel < rules.bannerFromLevel) return skip('belowBannerLevel');
  return SHOW;
}

const reservesBannerSpace = (isPass, hasRemoveAds) => !isPass && !hasRemoveAds;

const rewarded = (rules) => (rules.rewardedEnabled ? SHOW : skip('disabledRemotely'));

function endlessContinue(usedThisRun, rules) {
  if (!rules.rewardedEnabled) return skip('disabledRemotely');
  if (usedThisRun >= rules.endlessContinuesPerRun) return skip('continueLimit');
  return SHOW;
}

  return { STANDARD_RULES, interstitial, appOpen, banner, rewarded, endlessContinue };
})();
