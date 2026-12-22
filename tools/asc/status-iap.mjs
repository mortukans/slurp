// Read-only: the app's subscription groups, subscriptions and in-app purchases with state, LVA price and screenshot state.
//   node tools/asc/status-iap.mjs
import { asc } from './client.mjs';
import { APP, all } from './lib.mjs';
const shotState = async (p) => { try { return (await asc('GET', p)).data?.attributes?.assetDeliveryState?.state ?? 'none'; } catch { return 'none'; } };
for (const g of await all(`/apps/${APP}/subscriptionGroups?limit=50`)) {
  const gl = await all(`/subscriptionGroups/${g.id}/subscriptionGroupLocalizations`);
  console.log('group', g.id, g.attributes.referenceName, gl.map(l => `${l.attributes.locale}:${l.attributes.state}`).join(','));
  for (const s of await all(`/subscriptionGroups/${g.id}/subscriptions?limit=50`)) {
    const prices = await all(`/subscriptions/${s.id}/prices?limit=200&include=subscriptionPricePoint,territory`);
    const r = await asc('GET', `/subscriptions/${s.id}/prices?filter[territory]=LVA&include=subscriptionPricePoint`);
    const lva = r.included?.find(x => x.type === 'subscriptionPricePoints')?.attributes?.customerPrice;
    const offers = await all(`/subscriptions/${s.id}/introductoryOffers?limit=200`);
    const locs = await all(`/subscriptions/${s.id}/subscriptionLocalizations`);
    console.log('  sub', s.id, s.attributes.productId, s.attributes.state, 'LVA €' + lva, 'prices', prices.length, 'trials', offers.length,
      offers[0] ? `${offers[0].attributes.offerMode}/${offers[0].attributes.duration}` : '', 'loc', locs.map(l => l.attributes.state).join(','),
      'shot', await shotState(`/subscriptions/${s.id}/appStoreReviewScreenshot`));
  }
}
for (const i of await all(`/apps/${APP}/inAppPurchasesV2?limit=200`)) {
  let lva = '?';
  try {
    const r = await asc('GET', `/inAppPurchasePriceSchedules/${i.id}/manualPrices?include=inAppPurchasePricePoint,territory`);
    lva = r.included?.find(x => x.type === 'inAppPurchasePricePoints')?.attributes?.customerPrice;
  } catch { /* none */ }
  const locs = await all(`/v2/inAppPurchases/${i.id}/inAppPurchaseLocalizations`);
  console.log('iap', i.id, i.attributes.productId, i.attributes.inAppPurchaseType, i.attributes.state, 'LVA €' + lva,
    'loc', locs.map(l => l.attributes.state).join(','), 'shot', await shotState(`/v2/inAppPurchases/${i.id}/appStoreReviewScreenshot`));
}
