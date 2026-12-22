// App Store listing texts for Slurp! Noodle Escape 1.0 (en-US). Idempotent: PATCHes whatever exists.
//   node tools/asc/listing.mjs          → set texts, URLs, copyright, App Review contact + notes, then read back
//   node tools/asc/listing.mjs --check  → read back only
// Source texts: handoff/07_APP_STORE/listing.md and review-notes.md. Does NOT submit and does NOT touch screenshots.
import { asc } from './client.mjs';

const APP = '6850788950';
const LOCALE = 'en-US';
const SITE = 'https://mortukans.github.io/slurp';
const SUPPORT_URL = `${SITE}/`;
const PRIVACY_URL = `${SITE}/privacy.html`;
const COPYRIGHT = '2026 Mārtiņš Mortukāns';
// App Review contact: the owner's existing contact, copied from the Sling Summit version in App Store Connect.
const CONTACT_FROM_APP = '6849858199';

const SUBTITLE = 'Untangle the ramen puzzle';
const PROMO = "A new Daily Bowl waits every morning. Tap a noodle, watch it whip through the air into Udo's mouth, empty the bowl and find the painting underneath.";
const KEYWORDS = 'tap,cozy,relax,brain,food,cooking,chef,bowl,logic,levels,offline,casual,cute,asmr,daily,tangle,calm';
const DESCRIPTION = `Tap a noodle. It slides out, whips through the air and lands in Udo's mouth. Slurp!
Every noodle leaves in the direction it looks. If something is in the way, it bumps. Find the one that is free.
Empty the bowl and see the painting hidden on the bottom.

HOW TO PLAY
- Look at the faces. A noodle goes where it is looking.
- Is the way in front of it clear? Tap. It gets slurped up.
- Is it blocked? It bumps, and you lose one of three hearts.
- Clear the whole bowl to win up to three stars.

No timers and no dead ends: a noodle that leaves never blocks another one. Take as long as you like.

300 BOWLS IN SIX PLACES
Start at a lantern-lit ramen counter and eat your way through a sunny trattoria, a green pho garden, a beach bar, a diner in space and a royal banquet. Bowls come round, square and in the shape of a heart, a fish, a cat or a star.

NEW IDEAS ALONG THE WAY
- Toppings that block the way until the noodles around them are gone
- Noodles with two heads
- Pairs that are tied together
- Frozen noodles that have to thaw
- Pepper noodles that must leave before they burn
- Silver lids with a surprise under them

MORE TO DO
- Daily Bowl: one new board every day, the same for everyone
- Midnight Menu: bowls keep coming, three hearts are all you get
- 30 paintings to find, 12 bowl rims and six hats for Udo
- Udo's kitchen: use your stars to fill it with a lucky frog, a radio and more

GOOD TO KNOW
- Slurp! is free to play and shows ads. They come between bowls, never in the middle of one.
- You can play without an internet connection. Reward ads need one.
- Coins, hints and helpers can be earned by playing. Buying is up to you.

NO-ADS PASS (OPTIONAL SUBSCRIPTION)
The pass removes banners, ads between bowls and ads when you come back. You also get 3 free hints and 50 coins every day, the Crown for Udo and the Midnight Gold rim.
- Yearly: EUR 19.99 per year, with a 7-day free trial for new subscribers
- Monthly: EUR 3.99 per month
Prices can differ by country. You see the exact price before you buy.
Payment is charged to your Apple Account when you confirm, or when the free trial ends. The subscription renews by itself unless you cancel at least 24 hours before the end of the trial or period. Manage or cancel it in your Apple Account settings. If you do not want a subscription, "Remove Ads forever" is a single payment.

Terms of use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy policy: ${PRIVACY_URL}

Questions or ideas? Visit ${SUPPORT_URL} or write to mortukans@gmail.com.`;

const REVIEW_NOTES = `Slurp! Noodle Escape is an original tap puzzle: each noodle leaves in the direction its face looks; tap the one whose way is clear. No account or sign-in is needed.

This build shows Google AdMob TEST ads.

- Consent: after finishing level 3 (about 2 minutes) Google's UMP consent form appears in the EEA/UK/CH, then the App Tracking Transparency prompt (not shown if "Allow Apps to Request to Track" is off). No ad is requested before this. Settings > Ad choices reopens the form where required.
- Ads: interstitial between levels from level 4, banner on the play screen from level 6, app-open ad only when returning after 4+ hours from day 2. Never during a level or at app start. Rewarded ads are always optional (e.g. "Get 2 hearts" after a lost level).
- Purchases: Map > "No ads" button, or Shop tab (No-Ads Pass monthly/yearly with 1-week free trial, Remove Ads forever, coin packs). Restore: Settings, No-Ads Pass screen, end of Shop.
- Daily Bowl reminder: optional local notification, asked from day 3 or in Settings.
- Midnight Menu (endless mode) opens after level 10.`;

const checkOnly = process.argv.includes('--check');

const versions = (await asc('GET', `/apps/${APP}/appStoreVersions?filter[platform]=IOS&limit=10`)).data;
const ver = versions.find(v => ['PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED'].includes(v.attributes.appStoreState));
if (!ver) throw new Error('No editable App Store version found: ' + versions.map(v => `${v.attributes.versionString}/${v.attributes.appStoreState}`).join(', '));
const vl = (await asc('GET', `/appStoreVersions/${ver.id}/appStoreVersionLocalizations`)).data.find(l => l.attributes.locale === LOCALE);
const info = (await asc('GET', `/apps/${APP}/appInfos`)).data.find(i => (i.attributes.appStoreState ?? i.attributes.state) !== 'READY_FOR_DISTRIBUTION');
const il = (await asc('GET', `/appInfos/${info.id}/appInfoLocalizations`)).data.find(l => l.attributes.locale === LOCALE);

if (!checkOnly) {
  for (const [k, v, max] of [['subtitle', SUBTITLE, 30], ['promotionalText', PROMO, 170], ['keywords', KEYWORDS, 100], ['description', DESCRIPTION, 4000], ['notes', REVIEW_NOTES, 4000]])
    if ([...v].length > max) throw new Error(`${k} too long: ${[...v].length}/${max}`);

  const siteUp = await fetch(PRIVACY_URL).then(r => r.ok).catch(() => false);
  if (!siteUp) console.log(`WARNING: ${PRIVACY_URL} does not answer yet. Turn on GitHub Pages (docs/site) before submitting.`);

  await asc('PATCH', `/appStoreVersions/${ver.id}`, { data: { type: 'appStoreVersions', id: ver.id, attributes: { copyright: COPYRIGHT } } });
  await asc('PATCH', `/appStoreVersionLocalizations/${vl.id}`, { data: { type: 'appStoreVersionLocalizations', id: vl.id, attributes: {
    description: DESCRIPTION, keywords: KEYWORDS, promotionalText: PROMO, supportUrl: SUPPORT_URL, marketingUrl: SUPPORT_URL } } });
  await asc('PATCH', `/appInfoLocalizations/${il.id}`, { data: { type: 'appInfoLocalizations', id: il.id, attributes: {
    subtitle: SUBTITLE, privacyPolicyUrl: PRIVACY_URL } } });

  const src = (await asc('GET', `/apps/${CONTACT_FROM_APP}/appStoreVersions?limit=1`)).data[0];
  const c = (await asc('GET', `/appStoreVersions/${src.id}/appStoreReviewDetail`)).data.attributes;
  const rAttrs = { contactFirstName: c.contactFirstName, contactLastName: c.contactLastName, contactPhone: c.contactPhone,
    contactEmail: c.contactEmail, demoAccountRequired: false, notes: REVIEW_NOTES };
  let rd = null;
  try { rd = (await asc('GET', `/appStoreVersions/${ver.id}/appStoreReviewDetail`)).data; } catch { /* none yet */ }
  if (rd) await asc('PATCH', `/appStoreReviewDetails/${rd.id}`, { data: { type: 'appStoreReviewDetails', id: rd.id, attributes: rAttrs } });
  else await asc('POST', '/appStoreReviewDetails', { data: { type: 'appStoreReviewDetails', attributes: rAttrs,
    relationships: { appStoreVersion: { data: { type: 'appStoreVersions', id: ver.id } } } } });
  console.log('written.');
}

// Read back
const v2 = (await asc('GET', `/appStoreVersions/${ver.id}`)).data.attributes;
const l2 = (await asc('GET', `/appStoreVersionLocalizations/${vl.id}`)).data.attributes;
const i2 = (await asc('GET', `/appInfoLocalizations/${il.id}`)).data.attributes;
let r2 = null;
try { r2 = (await asc('GET', `/appStoreVersions/${ver.id}/appStoreReviewDetail`)).data?.attributes; } catch { /* none */ }
const same = (a, b) => (a ?? '') === b ? 'ok' : 'DIFFERENT';
console.log(`version ${v2.versionString} (${v2.appStoreState}) copyright: ${v2.copyright} [${same(v2.copyright, COPYRIGHT)}]`);
console.log(`name: ${i2.name}\nsubtitle: ${i2.subtitle} [${same(i2.subtitle, SUBTITLE)}]\nprivacy: ${i2.privacyPolicyUrl} [${same(i2.privacyPolicyUrl, PRIVACY_URL)}]`);
console.log(`support: ${l2.supportUrl} [${same(l2.supportUrl, SUPPORT_URL)}]  marketing: ${l2.marketingUrl} [${same(l2.marketingUrl, SUPPORT_URL)}]`);
console.log(`keywords (${(l2.keywords ?? '').length}): [${same(l2.keywords, KEYWORDS)}]  promo (${(l2.promotionalText ?? '').length}): [${same(l2.promotionalText, PROMO)}]`);
console.log(`description (${(l2.description ?? '').length}) [${same(l2.description, DESCRIPTION)}]:\n  ${(l2.description ?? '').split('\n').slice(0, 3).join('\n  ')}`);
console.log(r2 ? `review contact: ${r2.contactFirstName} ${r2.contactLastName ? r2.contactLastName[0] + '.' : ''} (email ${r2.contactEmail ? 'set' : 'MISSING'}, phone ${r2.contactPhone ? 'set' : 'MISSING'}), demo account: ${r2.demoAccountRequired}, notes ${(r2.notes ?? '').length} chars [${same(r2.notes, REVIEW_NOTES)}]` : 'review details: none');
