// Offline-safe migration of legacy public catalog images to the local NestJS media directory.
// Dry run by default. With --apply downloads every required file, validates it,
// then updates only matching catalog rows in PostgreSQL. Never deletes Supabase objects.
import 'dotenv/config';
import { readFile, mkdir, writeFile, rename, stat, rm } from 'node:fs/promises';
import { createHash, randomUUID } from 'node:crypto';
import { join, resolve } from 'node:path';
import { PrismaClient } from '../dist/generated/prisma/client.js';
import { PrismaPg } from '@prisma/adapter-pg';

const rows = JSON.parse(await readFile(new URL('../import-data/engi_catalog_components.json', import.meta.url), 'utf8'));
const apply = process.argv.includes('--apply');
const dir = resolve(process.env.CATALOG_MEDIA_DIR || './var/catalog-images');
const base = (process.env.MEDIA_PUBLIC_BASE_URL || 'http://localhost:3000').replace(/\/$/, '');
if (!process.env.DATABASE_URL) throw new Error('DATABASE_URL required');
if (!/^https?:\/\/[^/]+$/.test(base)) throw new Error('MEDIA_PUBLIC_BASE_URL must be an http(s) origin with no path');
if (process.env.NODE_ENV === 'production' && !base.startsWith('https://')) {
  throw new Error('MEDIA_PUBLIC_BASE_URL must be HTTPS in production');
}
const origin = 'https://igurgrwdogtszjlkdydu.supabase.co';
const prefix = origin + '/storage/v1/object/public/component-images/';
const validWebp = bytes => bytes.length > 12 &&
  bytes.toString('ascii', 0, 4) === 'RIFF' && bytes.toString('ascii', 8, 12) === 'WEBP';
if (!Array.isArray(rows) || rows.length !== 50) throw new Error('Unexpected legacy image snapshot size');
const images = rows.map(row => {
  if (!/^EB-\d{4}$/.test(row.catalog_id)) throw new Error('Unexpected catalog id');
  const url = String(row.image_url || '');
  if (!url.startsWith(prefix) ||
      !/^https:\/\/igurgrwdogtszjlkdydu\.supabase\.co\/storage\/v1\/object\/public\/component-images\/[0-9]+\.webp$/.test(url)) {
    throw new Error('Unexpected legacy image URL for ' + row.catalog_id);
  }
  const filename = createHash('sha256').update(row.catalog_id).digest('hex') + '.webp';
  return { id: row.catalog_id, url, filename,
    publicUrl: base + '/media/catalog/' + filename };
});
const prisma = new PrismaClient({ adapter: new PrismaPg({ connectionString: process.env.DATABASE_URL }) });
try {
  const current = await prisma.catalogComponent.findMany({
    where: { id: { in: images.map(x => x.id) } }, select: { id: true, imageUrl: true },
  });
  const byId = new Map(current.map(x => [x.id, x]));
  const pending = [];
  let completed = 0;
  for (const image of images) {
    const found = byId.get(image.id);
    if (!found) throw new Error('Missing catalog row: ' + image.id + '; import catalog first');
    if (found.imageUrl === image.publicUrl) { completed++; continue; }
    if (found.imageUrl !== image.url) {
      throw new Error('Image URL was independently edited for ' + image.id + '; refusing to overwrite');
    }
    pending.push(image);
  }
  console.log(JSON.stringify({ mode: apply ? 'APPLY' : 'DRY_RUN',
    images: images.length, alreadyMigrated: completed, toDownloadAndLink: pending.length,
    localDirectory: dir, publicBase: base }, null, 2));
  if (!apply) { console.log('Dry run only. No files or database rows changed.'); process.exit(0); }

  await mkdir(dir, { recursive: true });
  for (const image of pending) {
    const filepath = join(dir, image.filename);
    let validExisting = false;
    try {
      const info = await stat(filepath);
      if (info.size > 12 && info.size <= 5 * 1024 * 1024) {
        const bytes = await readFile(filepath);
        validExisting = validWebp(bytes);
      }
    } catch (e) {
      if (e.code !== 'ENOENT') throw e;
    }
    if (validExisting) continue;
    const response = await fetch(image.url, { redirect: 'error', signal: AbortSignal.timeout(20000) });
    if (!response.ok) throw new Error('Cannot download image ' + image.id + ': HTTP ' + response.status);
    if (!(response.headers.get('content-type') || '').toLowerCase().startsWith('image/webp')) {
      throw new Error('Unexpected content type for image ' + image.id);
    }
    const declaredSize = Number(response.headers.get('content-length') || 0);
    if (declaredSize > 5 * 1024 * 1024) throw new Error('Image too large: ' + image.id);
    const bytes = Buffer.from(await response.arrayBuffer());
    if (bytes.length > 5 * 1024 * 1024 || !validWebp(bytes)) {
      throw new Error('Invalid WEBP downloaded for ' + image.id);
    }
    const temp = filepath + '.' + randomUUID() + '.tmp';
    try { await writeFile(temp, bytes, { flag: 'wx' }); await rename(temp, filepath); }
    finally { await rm(temp, { force: true }); }
    console.log('Downloaded ' + image.id + ' (' + bytes.length + ' bytes)');
  }

  // Only update the database once all image files exist and are valid.
  await prisma.$transaction(async tx => {
    for (const image of pending) {
      const result = await tx.catalogComponent.updateMany({
        where: { id: image.id, imageUrl: image.url }, data: { imageUrl: image.publicUrl },
      });
      if (result.count !== 1) throw new Error('Concurrent change on ' + image.id + ', transaction rolled back');
    }
  }, { timeout: 120000 });
  const remaining = await prisma.catalogComponent.count({
    where: { id: { in: images.map(x => x.id) }, imageUrl: { startsWith: origin } },
  });
  if (remaining !== 0) throw new Error('Some catalog image URLs still depend on legacy host');
  console.log('Verified 50 catalog images now served by NestJS. Remember to back up ' + dir);
} finally { await prisma.$disconnect(); }
