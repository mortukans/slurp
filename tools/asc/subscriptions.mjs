// Creates the "No-Ads Pass" subscription group and its two auto-renewing products. Idempotent.
//   node tools/asc/subscriptions.mjs
// Prices from handoff/02_DESIGN/MONETIZATION.md: yearly €19.99 with a 1-week free trial for new subscribers, monthly €3.99.
// Base territory Latvia (closest LVA price point), Apple's equalised price everywhere else; available in all territories.
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { asc } from './client.mjs';
import { APP, all, closest, uploadShot } from './lib.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const SHOT = path.join(here, '..', '..', 'handoff', '06_SCREENS', '19_pass.png');
const GROUP = { ref: 'No-Ads Pass', name: 'No-Ads Pass' };
const NOTE = 'Open the Shop tab and tap "See the pass" to reach the No-Ads Pass paywall.';
const DESC = 'No forced ads, 3 free hints and 50 coins every day';
const PRODUCTS = [
  { productId: 'lv.slurp.pass.yearly', name: 'No-Ads Pass Yearly', period: 'ONE_YEAR', level: 1, price: '19.99', title: 'No-Ads Pass Yearly', trial: true },
  { productId: 'lv.slurp.pass.monthly', name: 'No-Ads Pass Monthly', period: 'ONE_MONTH', level: 2, price: '3.99', title: 'No-Ads Pass Monthly', trial: false },
];

let group = (await all(`/apps/${APP}/subscriptionGroups`)).find(g => g.attributes.referenceName === GROUP.ref);
if (!group) {
  group = (await asc('POST', '/subscriptionGroups', { data: { type: 'subscriptionGroups', attributes: { referenceName: GROUP.ref },
    relationships: { app: { data: { type: 'apps', id: APP } } } } })).data;
  console.log('group created', group.id);
} else console.log('group exists', group.id);
const gl = await all(`/subscriptionGroups/${group.id}/subscriptionGroupLocalizations`);
if (!gl.some(l => l.attributes.locale === 'en-US')) {
  await asc('POST', '/subscriptionGroupLocalizations', { data: { type: 'subscriptionGroupLocalizations',
    attributes: { locale: 'en-US', name: GROUP.name }, relationships: { subscriptionGroup: { data: { type: 'subscriptionGroups', id: group.id } } } } });
  console.log('group localization added');
}

const territories = (await all('/territories?limit=200')).map(t => t.id);

for (const p of PRODUCTS) {
  let sub = (await all(`/subscriptionGroups/${group.id}/subscriptions`)).find(s => s.attributes.productId === p.productId);
  if (!sub) {
    sub = (await asc('POST', '/subscriptions', { data: { type: 'subscriptions',
      attributes: { name: p.name, productId: p.productId, subscriptionPeriod: p.period, groupLevel: p.level, familySharable: false, reviewNote: NOTE },
      relationships: { group: { data: { type: 'subscriptionGroups', id: group.id } } } } })).data;
    console.log(p.productId, 'created', sub.id);
  }
  const locs = await all(`/subscriptions/${sub.id}/subscriptionLocalizations`);
  if (!locs.some(l => l.attributes.locale === 'en-US')) {
    await asc('POST', '/subscriptionLocalizations', { data: { type: 'subscriptionLocalizations',
      attributes: { locale: 'en-US', name: p.title, description: DESC }, relationships: { subscription: { data: { type: 'subscriptions', id: sub.id } } } } });
    console.log(p.productId, 'localization added');
  }
  let avail = null;
  try { avail = (await asc('GET', `/subscriptions/${sub.id}/subscriptionAvailability`)).data; } catch { /* none */ }
  if (!avail) {
    await asc('POST', '/subscriptionAvailabilities', { data: { type: 'subscriptionAvailabilities', attributes: { availableInNewTerritories: true },
      relationships: { subscription: { data: { type: 'subscriptions', id: sub.id } },
        availableTerritories: { data: territories.map(id => ({ type: 'territories', id })) } } } });
    console.log(p.productId, 'available in', territories.length, 'territories');
  }
  const existing = await all(`/subscriptions/${sub.id}/prices?limit=200&include=territory`);
  const have = new Set(existing.map(e => e.relationships?.territory?.data?.id));
  if (have.size < territories.length) {
    const points = await all(`/subscriptions/${sub.id}/pricePoints?filter[territory]=LVA&limit=200`);
    const base = closest(points, p.price);
    console.log(p.productId, 'LVA price point', base.attributes.customerPrice);
    const eq = await all(`/subscriptionPricePoints/${base.id}/equalizations?limit=200&include=territory`);
    const targets = [{ id: base.id, territory: 'LVA' }, ...eq.map(e => ({ id: e.id, territory: e.relationships.territory.data.id }))].filter(t => !have.has(t.territory));
    let ok = 0;
    for (const t of targets) {
      try {
        await asc('POST', '/subscriptionPrices', { data: { type: 'subscriptionPrices', attributes: { preserveCurrentPrice: false },
          relationships: { subscription: { data: { type: 'subscriptions', id: sub.id } },
            subscriptionPricePoint: { data: { type: 'subscriptionPricePoints', id: t.id } },
            territory: { data: { type: 'territories', id: t.territory } } } } });
        ok++;
      } catch (e) { console.log(' price', t.territory, e.message.slice(0, 160)); }
    }
    console.log(p.productId, 'prices set in', ok, 'territories');
  }
  if (p.trial) {
    const offers = await all(`/subscriptions/${sub.id}/introductoryOffers?limit=200&include=territory`);
    const haveT = new Set(offers.map(o => o.relationships?.territory?.data?.id));
    let ok = 0;
    for (const t of territories.filter(t => !haveT.has(t))) {
      try {
        await asc('POST', '/subscriptionIntroductoryOffers', { data: { type: 'subscriptionIntroductoryOffers',
          attributes: { duration: 'ONE_WEEK', offerMode: 'FREE_TRIAL', numberOfPeriods: 1 },
          relationships: { subscription: { data: { type: 'subscriptions', id: sub.id } }, territory: { data: { type: 'territories', id: t } } } } });
        ok++;
      } catch (e) { console.log(' trial', t, e.message.slice(0, 160)); }
    }
    if (ok) console.log(p.productId, '1-week free trial added in', ok, 'territories');
  }
  let shot = null;
  try { shot = (await asc('GET', `/subscriptions/${sub.id}/appStoreReviewScreenshot`)).data; } catch { /* none yet */ }
  if (shot && !['COMPLETE', 'UPLOAD_COMPLETE'].includes(shot.attributes?.assetDeliveryState?.state)) {
    console.log(p.productId, 'review screenshot state', shot.attributes?.assetDeliveryState?.state, '→ re-uploading');
    await asc('DELETE', `/subscriptionAppStoreReviewScreenshots/${shot.id}`); shot = null;
  }
  if (!shot) {
    await uploadShot('subscriptionAppStoreReviewScreenshots', 'subscription', 'subscriptions', sub.id, SHOT);
    console.log(p.productId, 'review screenshot uploaded');
  }
  console.log(p.productId, 'state', (await asc('GET', `/subscriptions/${sub.id}`)).data.attributes.state);
}
