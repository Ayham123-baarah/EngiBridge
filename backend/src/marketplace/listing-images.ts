import { BadRequestException, NotFoundException } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { mkdir, readFile, rm, writeFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import sharp from 'sharp';

export const MAX_IMAGES = 5;
export const MAX_BYTES = 5 * 1024 * 1024;
const MAX_PIXELS = 16_000_000;
const UUID = /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/;
export const IMAGE_NAME = /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}\.webp$/;
export interface ListingImageUpload { buffer: Buffer }

function root() {
  return resolve(process.env.LISTING_MEDIA_DIR || './var/listing-images');
}
function directory(id: string) {
  if (!UUID.test(id)) throw new NotFoundException('Image not found');
  return resolve(root(), id);
}

export async function normalizeImage(file: ListingImageUpload): Promise<Buffer> {
  if (!Buffer.isBuffer(file?.buffer) || !file.buffer.length || file.buffer.length > MAX_BYTES) {
    throw new BadRequestException('Each image must be at most 5 MiB');
  }
  try {
    const image = sharp(file.buffer, { limitInputPixels: MAX_PIXELS, failOn: 'warning' });
    const meta = await image.metadata();
    if (!['jpeg', 'png', 'webp'].includes(meta.format ?? '') ||
        (meta.pages ?? 1) !== 1 || !meta.width || !meta.height ||
        meta.width * meta.height > MAX_PIXELS) throw new Error('Unsupported image');
    return await image.rotate().resize(1600, 1600, {
      fit: 'inside', withoutEnlargement: true,
    }).webp({ quality: 82 }).toBuffer();
  } catch {
    throw new BadRequestException('Use a valid still JPG, PNG or WebP image (up to 16 MP)');
  }
}

export async function storeImages(id: string, files: ListingImageUpload[]): Promise<string[]> {
  if (!files.length || files.length > MAX_IMAGES) throw new BadRequestException('Choose 1 to 5 images');
  const dir = directory(id);
  await mkdir(root(), { recursive: true, mode: 0o700 });
  await mkdir(dir, { mode: 0o700 });
  try {
    const names: string[] = [];
    for (const file of files) {
      const bytes = await normalizeImage(file);
      const name = randomUUID() + '.webp';
      await writeFile(resolve(dir, name), bytes, { flag: 'wx', mode: 0o600 });
      names.push(name);
    }
    return names;
  } catch (error) {
    await rm(dir, { recursive: true, force: true });
    throw error;
  }
}
// New files use immutable names, so a failed or competing edit cannot
// overwrite the currently published images.
export async function appendImages(id: string, files: ListingImageUpload[]): Promise<string[]> {
  if (!files.length) return [];
  if (files.length > MAX_IMAGES) throw new BadRequestException('Choose up to 5 images');
  const dir = directory(id);
  await mkdir(dir, { recursive: true, mode: 0o700 });
  const names: string[] = [];
  try {
    for (const file of files) {
      const bytes = await normalizeImage(file);
      const name = randomUUID() + '.webp';
      await writeFile(resolve(dir, name), bytes, { flag: 'wx', mode: 0o600 });
      names.push(name);
    }
    return names;
  } catch (error) {
    await removeImageFiles(id, names);
    throw error;
  }
}

export async function removeImageFiles(id: string, names: string[]) {
  for (const name of names) {
    if (!IMAGE_NAME.test(name)) throw new NotFoundException('Image not found');
    await rm(resolve(directory(id), name), { force: true });
  }
}

export async function removeImages(id: string) {
  await rm(directory(id), { recursive: true, force: true });
}
export async function readImage(id: string, name: string) {
  if (!IMAGE_NAME.test(name)) throw new NotFoundException('Image not found');
  try {
    return await readFile(resolve(directory(id), name));
  } catch (error) {
    if ((error as NodeJS.ErrnoException).code === 'ENOENT') throw new NotFoundException('Image not found');
    throw error;
  }
}
