// Age rating declaration (no objectionable content, ads yes) and category Games › Puzzle, Casual. Idempotent.
//   node tools/asc/appinfo.mjs
// The secondary category cannot also be Games, so "Casual" goes in as the second Games subcategory.
import { asc } from './client.mjs';
import { APP } from './lib.mjs';

const infos = (await asc('GET', `/apps/${APP}/appInfos`)).data;
const info = infos.find(i => !['READY_FOR_DISTRIBUTION', 'REPLACED_WITH_NEW_INFO'].includes(i.attributes.state)) ?? infos[0];
console.log('appInfo', info.id, info.attributes.state);

try {
  await asc('PATCH', `/appInfos/${info.id}`, { data: { type: 'appInfos', id: info.id, relationships: {
    primaryCategory: { data: { type: 'appCategories', id: 'GAMES' } },
    primarySubcategoryOne: { data: { type: 'appCategories', id: 'GAMES_PUZZLE' } },
    primarySubcategoryTwo: { data: { type: 'appCategories', id: 'GAMES_CASUAL' } } } } });
  console.log('category set: Games › Puzzle, Casual');
} catch (e) { console.log('category:', e.message.slice(0, 300)); }

const decl = (await asc('GET', `/appInfos/${info.id}/ageRatingDeclaration`)).data;
const skip = ['kidsAgeBand', 'ageRatingOverride', 'ageRatingOverrideV2', 'koreaAgeRatingOverride', 'developerAgeRatingInfoUrl', 'gracRatingClassificationNumber'];
// Booleans: only advertising is true (sharedLocation, datingAndRelationships, gambling, lootBox, chat, UGC, web access … false).
// Frequency questions: NONE.
const attrs = Object.fromEntries(Object.keys(decl.attributes).filter(k => !skip.includes(k))
  .map(k => [k, typeof decl.attributes[k] === 'boolean' ? (k === 'advertising') : 'NONE']));
const BOOLS = ['advertising', 'gambling', 'lootBox', 'messagingAndChat', 'parentalControls', 'ageAssurance', 'sharedLocation', 'socialMedia',
  'socialMediaAgeRestricted', 'datingAndRelationships', 'healthOrWellnessTopics', 'unrestrictedWebAccess', 'userGeneratedContent', 'contests'];
for (const k of BOOLS) if (k in attrs && attrs[k] === 'NONE') attrs[k] = k === 'advertising';
for (let t = 0; t < 40; t++) {
  try {
    await asc('PATCH', `/ageRatingDeclarations/${decl.id}`, { data: { type: 'ageRatingDeclarations', id: decl.id, attributes: attrs } });
    console.log('age rating answered'); break;
  } catch (e) {
    const bools = [...e.message.matchAll(/attribute '(\w+)'\. Expected a BOOLEAN/gi)].map(m => m[1]);
    const enums = [...e.message.matchAll(/attribute '(\w+)'\. Expected (?:an? )?(?:ENUM|STRING)/gi)].map(m => m[1]);
    if (!bools.length && !enums.length) { console.log('age rating:', e.message.slice(0, 400)); break; }
    for (const k of bools) attrs[k] = k === 'advertising';
    for (const k of enums) attrs[k] = 'NONE';
  }
}
const after = (await asc('GET', `/appInfos/${info.id}/ageRatingDeclaration`)).data.attributes;
console.log(JSON.stringify(after));
const now = (await asc('GET', `/appInfos/${info.id}?include=primaryCategory,primarySubcategoryOne,primarySubcategoryTwo,secondaryCategory`)).data.relationships;
console.log('categories', ['primaryCategory', 'primarySubcategoryOne', 'primarySubcategoryTwo', 'secondaryCategory'].map(k => `${k}=${now[k]?.data?.id ?? '-'}`).join(' '));
