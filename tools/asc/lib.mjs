// Shared helpers for the product scripts: paging, closest price point, review-screenshot upload.
import { readFileSync, writeFileSync, unlinkSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import os from 'node:os';
import path from 'node:path';
import { createHash } from 'node:crypto';
import { asc } from './client.mjs';

export const APP = '6850788950';

export async function all(p) {
  const out = []; let next = p;
  while (next) {
    const r = await asc('GET', next);
    out.push(...r.data);
    next = r.links?.next ? r.links.next.replace('https://api.appstoreconnect.apple.com/v1', '').replace('https://api.appstoreconnect.apple.com', '') : null;
  }
  return out;
}

// The price point whose customer price is closest to the wanted euro amount.
export function closest(points, euros) {
  const want = Number(euros);
  return points.reduce((best, x) => (!best || Math.abs(Number(x.attributes.customerPrice) - want) < Math.abs(Number(best.attributes.customerPrice) - want)) ? x : best, null);
}

// Reserve, upload (with curl: Node's fetch stalls on Apple's object storage), commit.
export async function uploadShot(type, relName, relType, ownerId, file) {
  const bytes = readFileSync(file);
  const res = (await asc('POST', `/${type}`, { data: { type, attributes: { fileName: path.basename(file), fileSize: bytes.length },
    relationships: { [relName]: { data: { type: relType, id: ownerId } } } } })).data;
  const tmp = path.join(os.tmpdir(), `asc-chunk-${process.pid}.bin`);
  for (const op of res.attributes.uploadOperations) {
    writeFileSync(tmp, bytes.subarray(op.offset, op.offset + op.length));
    const hdrs = op.requestHeaders.flatMap(h => ['-H', `${h.name}: ${h.value}`]);
    const code = execFileSync('curl', ['-s', '-m', '300', '--retry', '3', '-o', os.devNull, '-w', '%{http_code}', '-X', op.method, ...hdrs, '--data-binary', '@' + tmp, op.url]).toString();
    if (code !== '200' && code !== '201') throw new Error('upload ' + code);
  }
  try { unlinkSync(tmp); } catch { /* ignore */ }
  await asc('PATCH', `/${type}/${res.id}`, { data: { type, id: res.id,
    attributes: { uploaded: true, sourceFileChecksum: createHash('md5').update(bytes).digest('hex') } } });
  return res.id;
}
