// Creates Remove Ads (non-consumable) and the three coin packs (consumables). Idempotent.   node tools/asc/iaps.mjs
// Prices from handoff/02_DESIGN/MONETIZATION.md; base territory Latvia (closest LVA price point), equalised elsewhere.
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { asc } from './client.mjs';
import { APP, all, closest, uploadShot } from './lib.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const SHOT = path.join(here, '..', '..', 'handoff', '06_SCREENS', '18_shop.png');
const NOTE = 'Open the Shop tab from the bottom bar; this item is listed there.';
const ITEMS = [
  { productId: 'lv.slurp.removeads.forever', name: 'Remove Ads Forever', type: 'NON_CONSUMABLE', price: '7.99',
    title: 'Remove Ads forever', desc: 'Pay once. No banners, no ads between levels.' },
  { productId: 'lv.slurp.coins.small', name: 'Handful of Coins', type: 'CONSUMABLE', price: '1.99',
    title: 'Handful of Coins', desc: '500 coins for hints, helpers and skins' },
  { productId: 'lv.slurp.coins.medium', name: 'Big Bowl of Coins', type: 'CONSUMABLE', price: '4.99',
    title: 'Big Bowl of Coins', desc: '1500 coins for hints, helpers and skins' },
  { productId: 'lv.slurp.coins.large', name: 'Full Pot of Coins', type: 'CONSUMABLE', price: '9.99',
    title: 'Full Pot of Coins', desc: '4000 coins for hints, helpers and skins' },
];

const territories = (await all('/territories?limit=200')).map(t => t.id);
const existing = await all(`/apps/${APP}/inAppPurchasesV2?limit=200`);

for (const it of ITEMS) {
  let iap = existing.find(x => x.attributes.productId === it.productId);
  if (!iap) {
    iap = (await asc('POST', '/v2/inAppPurchases', { data: { type: 'inAppPurchases',
      attributes: { name: it.name, productId: it.productId, inAppPurchaseType: it.type, reviewNote: NOTE, familySharable: false },
      relationships: { app: { data: { type: 'apps', id: APP } } } } })).data;
    console.log(it.productId, 'created', iap.id);
  }
  const locs = await all(`/v2/inAppPurchases/${iap.id}/inAppPurchaseLocalizations`);
  if (!locs.some(l => l.attributes.locale === 'en-US')) {
    await asc('POST', '/inAppPurchaseLocalizations', { data: { type: 'inAppPurchaseLocalizations',
      attributes: { locale: 'en-US', name: it.title, description: it.desc }, relationships: { inAppPurchaseV2: { data: { type: 'inAppPurchases', id: iap.id } } } } });
    console.log(it.productId, 'localization added');
  }
  let avail = null;
  try { avail = (await asc('GET', `/v2/inAppPurchases/${iap.id}/inAppPurchaseAvailability`)).data; } catch { /* none */ }
  if (!avail) {
    await asc('POST', '/inAppPurchaseAvailabilities', { data: { type: 'inAppPurchaseAvailabilities', attributes: { availableInNewTerritories: true },
      relationships: { inAppPurchase: { data: { type: 'inAppPurchases', id: iap.id } },
        availableTerritories: { data: territories.map(id => ({ type: 'territories', id })) } } } });
    console.log(it.productId, 'available in', territories.length, 'territories');
  }
  let hasPrice = false;
  try { hasPrice = (await asc('GET', `/inAppPurchasePriceSchedules/${iap.id}/manualPrices?limit=1`)).data.length > 0; } catch { /* none */ }
  if (!hasPrice) {
    const points = await all(`/v2/inAppPurchases/${iap.id}/pricePoints?filter[territory]=LVA&limit=200`);
    const base = closest(points, it.price);
    await asc('POST', '/inAppPurchasePriceSchedules', { data: { type: 'inAppPurchasePriceSchedules', relationships: {
        inAppPurchase: { data: { type: 'inAppPurchases', id: iap.id } },
        baseTerritory: { data: { type: 'territories', id: 'LVA' } },
        manualPrices: { data: [{ type: 'inAppPurchasePrices', id: '${p0}' }] } } },
      included: [{ type: 'inAppPurchasePrices', id: '${p0}', attributes: { startDate: null },
        relationships: { inAppPurchasePricePoint: { data: { type: 'inAppPurchasePricePoints', id: base.id } } } }] });
    console.log(it.productId, 'price €' + base.attributes.customerPrice, '(base Latvia, equalised elsewhere)');
  }
  let shot = null;
  try { shot = (await asc('GET', `/v2/inAppPurchases/${iap.id}/appStoreReviewScreenshot`)).data; } catch { /* none */ }
  if (shot && !['COMPLETE', 'UPLOAD_COMPLETE'].includes(shot.attributes?.assetDeliveryState?.state)) {
    console.log(it.productId, 'review screenshot state', shot.attributes?.assetDeliveryState?.state, '→ re-uploading');
    await asc('DELETE', `/inAppPurchaseAppStoreReviewScreenshots/${shot.id}`); shot = null;
  }
  if (!shot) {
    await uploadShot('inAppPurchaseAppStoreReviewScreenshots', 'inAppPurchaseV2', 'inAppPurchases', iap.id, SHOT);
    console.log(it.productId, 'review screenshot uploaded');
  }
  console.log(it.productId, 'state', (await asc('GET', `/v2/inAppPurchases/${iap.id}`)).data.attributes.state);
}
